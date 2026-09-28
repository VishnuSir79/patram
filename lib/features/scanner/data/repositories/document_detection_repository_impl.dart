import 'dart:async';

import 'package:patram/core/diagnostics/pipeline_timing.dart';
import 'package:patram/features/scanner/data/datasources/camera_data_source.dart';
import 'package:patram/features/scanner/data/datasources/document_detection_engine.dart';
import 'package:patram/features/scanner/domain/entities/captured_page.dart';
import 'package:patram/features/scanner/domain/entities/document_detection.dart';
import 'package:patram/features/scanner/domain/entities/document_geometry.dart';
import 'package:patram/features/scanner/domain/entities/scanner_failure.dart';
import 'package:patram/features/scanner/domain/repositories/document_detection_repository.dart';

/// Bounded-rate, temporally stabilized document detection repository.
final class DocumentDetectionRepositoryImpl
    implements DocumentDetectionRepository {
  /// Creates the repository from camera and image-processing boundaries.
  DocumentDetectionRepositoryImpl(this._cameraDataSource, this._engine);

  static const _minimumFrameInterval = Duration(milliseconds: 160);
  static const _stableSmoothingFactor = 0.24;
  static const _movingSmoothingFactor = 0.68;
  static const _jitterDeadband = 0.0045;
  static const _stableMovementThreshold = 0.012;
  static const _movingMovementThreshold = 0.055;
  static const _candidateAgreementThreshold = 0.038;
  static const _confidenceSmoothingFactor = 0.42;
  static const _initialLockObservations = 2;
  static const _replacementLockObservations = 3;
  static const _missesBeforeClearing = 3;
  static const _fullFrameRecheckInterval = 8;

  final CameraDataSource _cameraDataSource;
  final DocumentDetectionEngine _engine;
  final StreamController<DocumentDetection> _detections =
      StreamController<DocumentDetection>.broadcast();

  DateTime? _lastAnalysisStartedAt;
  DocumentCorners? _stabilizedCorners;
  double _stabilizedConfidence = 0;
  DocumentCorners? _pendingCorners;
  double _pendingConfidence = 0;
  int _pendingObservations = 0;
  bool _analysisInFlight = false;
  bool _streaming = false;
  int _consecutiveMisses = 0;
  int _frameSequence = 0;

  @override
  Stream<DocumentDetection> get liveDetections => _detections.stream;

  @override
  Future<void> startLiveDetection() async {
    if (_streaming) {
      return;
    }
    _streaming = true;
    try {
      await _cameraDataSource.startFrameStream(_acceptFrame);
    } on Object {
      _streaming = false;
      rethrow;
    }
  }

  @override
  Future<void> stopLiveDetection() async {
    _streaming = false;
    _stabilizedCorners = null;
    _stabilizedConfidence = 0;
    _clearPendingCandidate();
    _consecutiveMisses = 0;
    _frameSequence = 0;
    await _cameraDataSource.stopFrameStream();
  }

  @override
  Future<DetectedDocument> detectCapturedDocument(CapturedPage page) async {
    try {
      final data = await PipelineTiming.measure(
        'scanner.image_processing.detect_document',
        () => _engine.detectImage(page.uri),
      );
      final result = data.result;
      return DetectedDocument(
        detection: result == null
            ? DocumentDetection.none(observedAt: page.createdAt)
            : DocumentDetection(
                corners: result.corners,
                confidence: result.confidence,
                observedAt: page.createdAt,
              ),
        imageSize: data.imageSize,
        previewBytes: data.previewBytes,
      );
    } on Object {
      throw const ScannerFailure(
        kind: ScannerFailureKind.detectionFailed,
        code: 'captured_document_detection_failed',
      );
    }
  }

  @override
  Future<void> dispose() async {
    try {
      await stopLiveDetection();
    } on Object {
      // Camera disposal remains owned by the scanner repository.
    }
    await _detections.close();
  }

  Future<void> _acceptFrame(CameraFrameData frame) async {
    if (!_streaming || _analysisInFlight) {
      return;
    }
    final previousStart = _lastAnalysisStartedAt;
    if (previousStart != null &&
        frame.observedAt.difference(previousStart) < _minimumFrameInterval) {
      return;
    }
    _lastAnalysisStartedAt = frame.observedAt;
    _analysisInFlight = true;
    await _analyze(frame);
  }

  Future<void> _analyze(CameraFrameData frame) async {
    try {
      _frameSequence += 1;
      final useTrackedRegion =
          _stabilizedConfidence >= 0.64 &&
          _frameSequence % _fullFrameRecheckInterval != 0;
      final result = await _engine.detectFrame(
        frame,
        regionHint: useTrackedRegion ? _stabilizedCorners : null,
      );
      if (!_streaming || _detections.isClosed) {
        return;
      }
      if (result == null) {
        _consecutiveMisses += 1;
        if (_consecutiveMisses >= _missesBeforeClearing) {
          _stabilizedCorners = null;
          _stabilizedConfidence = 0;
          _clearPendingCandidate();
          _detections.add(DocumentDetection.none(observedAt: frame.observedAt));
        }
        return;
      }

      _consecutiveMisses = 0;
      final previous = _stabilizedCorners;
      if (previous == null) {
        _observePendingCandidate(result);
        if (_pendingObservations < _initialLockObservations) {
          return;
        }
        _stabilizedCorners = _pendingCorners;
        _stabilizedConfidence = _pendingConfidence;
        _clearPendingCandidate();
      } else if (_maximumMovementSquared(previous, result.corners) <=
          _movingMovementThreshold * _movingMovementThreshold) {
        final smoothingFactor = _smoothingFactor(previous, result.corners);
        _stabilizedCorners = previous.lerp(result.corners, smoothingFactor);
        _stabilizedConfidence =
            _stabilizedConfidence +
            ((result.confidence - _stabilizedConfidence) *
                _confidenceSmoothingFactor);
        _clearPendingCandidate();
      } else {
        _observePendingCandidate(result);
        if (_pendingObservations >= _replacementLockObservations &&
            _pendingConfidence >= _stabilizedConfidence - 0.08) {
          _stabilizedCorners = _pendingCorners;
          _stabilizedConfidence = _pendingConfidence;
          _clearPendingCandidate();
        }
      }
      _detections.add(
        DocumentDetection(
          corners: _stabilizedCorners,
          confidence: _stabilizedConfidence.clamp(0, 1),
          observedAt: frame.observedAt,
        ),
      );
    } on Object {
      if (_streaming && !_detections.isClosed) {
        _detections.add(DocumentDetection.none(observedAt: frame.observedAt));
      }
    } finally {
      _analysisInFlight = false;
    }
  }

  double _smoothingFactor(DocumentCorners previous, DocumentCorners current) {
    final maximumMovementSquared = _maximumMovementSquared(previous, current);
    final deadbandSquared = _jitterDeadband * _jitterDeadband;
    if (maximumMovementSquared <= deadbandSquared) {
      return 0;
    }
    final stableSquared = _stableMovementThreshold * _stableMovementThreshold;
    if (maximumMovementSquared <= stableSquared) {
      return _stableSmoothingFactor;
    }
    final movingSquared = _movingMovementThreshold * _movingMovementThreshold;
    if (maximumMovementSquared >= movingSquared) {
      return _movingSmoothingFactor;
    }
    final position =
        (maximumMovementSquared - stableSquared) /
        (movingSquared - stableSquared);
    return _stableSmoothingFactor +
        ((_movingSmoothingFactor - _stableSmoothingFactor) * position);
  }

  double _maximumMovementSquared(
    DocumentCorners previous,
    DocumentCorners current,
  ) {
    var maximumMovementSquared = 0.0;
    for (var index = 0; index < previous.points.length; index += 1) {
      final before = previous.points[index];
      final after = current.points[index];
      final dx = after.x - before.x;
      final dy = after.y - before.y;
      final movementSquared = (dx * dx) + (dy * dy);
      if (movementSquared > maximumMovementSquared) {
        maximumMovementSquared = movementSquared;
      }
    }
    return maximumMovementSquared;
  }

  void _observePendingCandidate(DetectionEngineResult result) {
    final pending = _pendingCorners;
    final agrees =
        pending != null &&
        _maximumMovementSquared(pending, result.corners) <=
            _candidateAgreementThreshold * _candidateAgreementThreshold;
    if (!agrees) {
      _pendingCorners = result.corners;
      _pendingConfidence = result.confidence;
      _pendingObservations = 1;
      return;
    }
    _pendingCorners = pending.lerp(result.corners, 0.46);
    _pendingConfidence =
        _pendingConfidence +
        ((result.confidence - _pendingConfidence) * _confidenceSmoothingFactor);
    _pendingObservations += 1;
  }

  void _clearPendingCandidate() {
    _pendingCorners = null;
    _pendingConfidence = 0;
    _pendingObservations = 0;
  }
}
