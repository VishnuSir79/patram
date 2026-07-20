import 'dart:async';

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

  static const _minimumFrameInterval = Duration(milliseconds: 220);
  static const _smoothingFactor = 0.38;
  static const _missesBeforeClearing = 2;

  final CameraDataSource _cameraDataSource;
  final DocumentDetectionEngine _engine;
  final StreamController<DocumentDetection> _detections =
      StreamController<DocumentDetection>.broadcast();

  DateTime? _lastAnalysisStartedAt;
  DocumentCorners? _stabilizedCorners;
  double _stabilizedConfidence = 0;
  bool _analysisInFlight = false;
  bool _streaming = false;
  int _consecutiveMisses = 0;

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
    _consecutiveMisses = 0;
    await _cameraDataSource.stopFrameStream();
  }

  @override
  Future<DetectedDocument> detectCapturedDocument(CapturedPage page) async {
    try {
      final data = await _engine.detectImage(page.uri);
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

  void _acceptFrame(CameraFrameData frame) {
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
    unawaited(_analyze(frame));
  }

  Future<void> _analyze(CameraFrameData frame) async {
    try {
      final result = await _engine.detectFrame(frame);
      if (!_streaming || _detections.isClosed) {
        return;
      }
      if (result == null) {
        _consecutiveMisses += 1;
        if (_consecutiveMisses >= _missesBeforeClearing) {
          _stabilizedCorners = null;
          _stabilizedConfidence = 0;
          _detections.add(DocumentDetection.none(observedAt: frame.observedAt));
        }
        return;
      }

      _consecutiveMisses = 0;
      final previous = _stabilizedCorners;
      _stabilizedCorners = previous == null
          ? result.corners
          : previous.lerp(result.corners, _smoothingFactor);
      _stabilizedConfidence = previous == null
          ? result.confidence
          : _stabilizedConfidence +
                ((result.confidence - _stabilizedConfidence) *
                    _smoothingFactor);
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
}
