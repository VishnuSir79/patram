import 'dart:async';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patram/features/scanner/data/datasources/camera_data_source.dart';
import 'package:patram/features/scanner/data/datasources/document_detection_engine.dart';
import 'package:patram/features/scanner/data/repositories/document_detection_repository_impl.dart';
import 'package:patram/features/scanner/domain/entities/document_detection.dart';
import 'package:patram/features/scanner/domain/entities/document_geometry.dart';

void main() {
  test('bounds analysis and reuses a stable ROI for the next frame', () async {
    final camera = _CameraDataSource();
    final engine = _DetectionEngine();
    final repository = DocumentDetectionRepositoryImpl(camera, engine);
    addTearDown(repository.dispose);
    final detections = <DocumentDetection>[];
    final subscription = repository.liveDetections.listen(detections.add);
    addTearDown(subscription.cancel);
    await repository.startLiveDetection();

    final startedAt = DateTime.utc(2026, 7, 31, 10);
    final first = camera.emit(_frame(startedAt));
    await Future<void>.delayed(Duration.zero);
    expect(engine.calls, 1);

    await camera.emit(_frame(startedAt.add(const Duration(milliseconds: 40))));
    expect(engine.calls, 1);

    engine.completeFirst(
      const DetectionEngineResult(corners: _corners, confidence: 0.82),
    );
    await first;
    await Future<void>.delayed(Duration.zero);
    expect(detections, isEmpty);

    await camera.emit(_frame(startedAt.add(const Duration(milliseconds: 180))));
    await Future<void>.delayed(Duration.zero);

    expect(engine.calls, 2);
    expect(engine.regionHints, [null, null]);
    expect(detections, hasLength(1));

    await camera.emit(_frame(startedAt.add(const Duration(milliseconds: 360))));
    await Future<void>.delayed(Duration.zero);

    expect(engine.calls, 3);
    expect(engine.regionHints, [null, null, _corners]);
    expect(detections, hasLength(2));
    expect(detections.last.corners, isNotNull);
  });

  test('holds a locked border inside the sensor-jitter deadband', () async {
    final camera = _CameraDataSource();
    final engine = _SequenceDetectionEngine([
      const DetectionEngineResult(corners: _corners, confidence: 0.82),
      const DetectionEngineResult(corners: _corners, confidence: 0.84),
      const DetectionEngineResult(corners: _jitteredCorners, confidence: 0.86),
    ]);
    final repository = DocumentDetectionRepositoryImpl(camera, engine);
    addTearDown(repository.dispose);
    final detections = <DocumentDetection>[];
    final subscription = repository.liveDetections.listen(detections.add);
    addTearDown(subscription.cancel);
    await repository.startLiveDetection();

    final startedAt = DateTime.utc(2026, 7, 31, 10);
    await camera.emit(_frame(startedAt));
    await camera.emit(_frame(startedAt.add(const Duration(milliseconds: 180))));
    await camera.emit(_frame(startedAt.add(const Duration(milliseconds: 360))));
    await Future<void>.delayed(Duration.zero);

    expect(detections, hasLength(2));
    expect(detections.last.corners, _corners);
  });
}

const _corners = DocumentCorners(
  topLeft: NormalizedPoint(x: 0.12, y: 0.1),
  topRight: NormalizedPoint(x: 0.88, y: 0.11),
  bottomRight: NormalizedPoint(x: 0.87, y: 0.9),
  bottomLeft: NormalizedPoint(x: 0.13, y: 0.89),
);

const _jitteredCorners = DocumentCorners(
  topLeft: NormalizedPoint(x: 0.122, y: 0.102),
  topRight: NormalizedPoint(x: 0.882, y: 0.112),
  bottomRight: NormalizedPoint(x: 0.872, y: 0.902),
  bottomLeft: NormalizedPoint(x: 0.132, y: 0.892),
);

CameraFrameData _frame(DateTime observedAt) {
  return CameraFrameData(
    luminance: Uint8List(16),
    width: 4,
    height: 4,
    rowStride: 4,
    rotationDegrees: 90,
    mirrored: false,
    observedAt: observedAt,
  );
}

final class _CameraDataSource implements CameraDataSource {
  Future<void> Function(CameraFrameData frame)? _consumer;

  Future<void> emit(CameraFrameData frame) {
    return _consumer!(frame);
  }

  @override
  CameraController? get previewController => null;

  @override
  Future<void> startFrameStream(
    Future<void> Function(CameraFrameData frame) onFrame,
  ) async {
    _consumer = onFrame;
  }

  @override
  Future<void> stopFrameStream() async {
    _consumer = null;
  }

  @override
  Future<XFile> capture() => throw UnimplementedError();

  @override
  Future<void> dispose() async {}

  @override
  Future<void> focusAt(Offset point) => throw UnimplementedError();

  @override
  Future<CameraSessionData> initialize({String? preferredCameraId}) {
    throw UnimplementedError();
  }

  @override
  Future<void> pause() async {}

  @override
  Future<void> setFlashMode(FlashMode mode) => throw UnimplementedError();

  @override
  Future<void> setZoom(double zoom) => throw UnimplementedError();
}

final class _DetectionEngine implements DocumentDetectionEngine {
  final _first = Completer<DetectionEngineResult?>();
  final List<DocumentCorners?> regionHints = [];
  var calls = 0;

  void completeFirst(DetectionEngineResult result) {
    _first.complete(result);
  }

  @override
  Future<DetectionEngineResult?> detectFrame(
    CameraFrameData frame, {
    DocumentCorners? regionHint,
  }) {
    regionHints.add(regionHint);
    calls += 1;
    if (calls == 1) {
      return _first.future;
    }
    return Future.value(
      const DetectionEngineResult(corners: _corners, confidence: 0.84),
    );
  }

  @override
  Future<CapturedDetectionData> detectImage(Uri uri) {
    throw UnimplementedError();
  }
}

final class _SequenceDetectionEngine implements DocumentDetectionEngine {
  _SequenceDetectionEngine(this._results);

  final List<DetectionEngineResult> _results;
  var _index = 0;

  @override
  Future<DetectionEngineResult?> detectFrame(
    CameraFrameData frame, {
    DocumentCorners? regionHint,
  }) async {
    return _results[_index++];
  }

  @override
  Future<CapturedDetectionData> detectImage(Uri uri) {
    throw UnimplementedError();
  }
}
