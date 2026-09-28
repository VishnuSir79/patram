import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patram/features/scanner/domain/entities/captured_page.dart';
import 'package:patram/features/scanner/domain/entities/document_detection.dart';
import 'package:patram/features/scanner/domain/entities/document_geometry.dart';
import 'package:patram/features/scanner/domain/entities/prepared_page.dart';
import 'package:patram/features/scanner/domain/entities/scanner_camera.dart';
import 'package:patram/features/scanner/domain/entities/scanner_controls.dart';
import 'package:patram/features/scanner/domain/entities/scanner_failure.dart';
import 'package:patram/features/scanner/domain/entities/scanner_session.dart';
import 'package:patram/features/scanner/domain/repositories/document_crop_repository.dart';
import 'package:patram/features/scanner/domain/repositories/document_detection_repository.dart';
import 'package:patram/features/scanner/domain/repositories/scanner_recovery_repository.dart';
import 'package:patram/features/scanner/domain/repositories/scanner_repository.dart';
import 'package:patram/features/scanner/presentation/providers/scanner_provider.dart';
import 'package:patram/features/scanner/presentation/providers/scanner_state.dart';

void main() {
  test('initializes camera and starts live document detection', () async {
    final scanner = _FakeScannerRepository();
    final detection = _FakeDetectionRepository();
    final harness = _ScannerHarness(scanner, detection, _FakeCropRepository());
    addTearDown(harness.dispose);

    await harness.waitForStatus(ScannerStatus.ready);

    expect(scanner.startInvocations, 1);
    expect(scanner.recoveryInvocations, 1);
    expect(detection.startInvocations, 1);
    expect(harness.state.session?.activeCamera, _backCamera);
    expect(harness.state.previewRevision, 1);
  });

  test('starts and cancels auto capture from stable edge proposals', () async {
    final scanner = _FakeScannerRepository();
    final detection = _FakeDetectionRepository();
    final harness = _ScannerHarness(scanner, detection, _FakeCropRepository());
    addTearDown(harness.dispose);
    await harness.waitForStatus(ScannerStatus.ready);

    for (var index = 0; index < 3; index += 1) {
      detection.emit(
        DocumentDetection(
          corners: _detectedCorners,
          confidence: 0.9,
          observedAt: DateTime.utc(2026, 7, 30, 12, 0, index),
        ),
      );
    }
    await harness.waitUntil(() => harness.state.autoCaptureCountdown == 3);

    detection.emit(
      DocumentDetection(
        corners: const DocumentCorners(
          topLeft: NormalizedPoint(x: 0.2, y: 0.12),
          topRight: NormalizedPoint(x: 0.8, y: 0.12),
          bottomRight: NormalizedPoint(x: 0.8, y: 0.88),
          bottomLeft: NormalizedPoint(x: 0.2, y: 0.88),
        ),
        confidence: 0.9,
        observedAt: DateTime.utc(2026, 7, 30, 12, 1),
      ),
    );
    await harness.waitUntil(() => harness.state.autoCaptureCountdown == null);

    expect(harness.state.status, ScannerStatus.ready);
    expect(scanner.captureInvocations, 0);
  });

  test('coordinates flash, zoom, focus, and camera switching', () async {
    final scanner = _FakeScannerRepository();
    final detection = _FakeDetectionRepository();
    final harness = _ScannerHarness(scanner, detection, _FakeCropRepository());
    addTearDown(harness.dispose);
    await harness.waitForStatus(ScannerStatus.ready);
    final controller = harness.controller;

    await controller.toggleFlash();
    expect(scanner.flashMode, ScannerFlashMode.torch);
    expect(harness.state.session?.flashMode, ScannerFlashMode.torch);

    controller.beginZoomGesture();
    controller.updateZoomGesture(3);
    controller.endZoomGesture();
    await harness.waitUntil(() => scanner.zoom == 3);
    expect(harness.state.session?.zoom, 3);

    const focusPoint = ScannerFocusPoint(x: 0.25, y: 0.75);
    await controller.focusAt(focusPoint);
    expect(scanner.focusPoint, focusPoint);

    await controller.switchCamera();
    expect(scanner.preferredCameraId, _frontCamera.id);
    expect(harness.state.session?.activeCamera, _frontCamera);
    expect(detection.stopInvocations, 1);
    expect(detection.startInvocations, 2);
    expect(harness.state.previewRevision, 2);
  });

  test('releases and reacquires camera across background lifecycle', () async {
    final scanner = _FakeScannerRepository();
    final detection = _FakeDetectionRepository();
    final harness = _ScannerHarness(scanner, detection, _FakeCropRepository());
    addTearDown(harness.dispose);
    await harness.waitForStatus(ScannerStatus.ready);

    await harness.controller.handleLifecycleState(AppLifecycleState.paused);
    expect(harness.state.status, ScannerStatus.suspended);
    expect(scanner.pauseInvocations, 1);
    expect(detection.stopInvocations, 1);

    await harness.controller.handleLifecycleState(AppLifecycleState.resumed);
    expect(harness.state.status, ScannerStatus.ready);
    expect(scanner.startInvocations, 2);
    expect(detection.startInvocations, 2);
  });

  test('retains original through manual crop and session handoff', () async {
    final scanner = _FakeScannerRepository();
    final detection = _FakeDetectionRepository();
    final crop = _FakeCropRepository();
    final harness = _ScannerHarness(scanner, detection, crop);
    addTearDown(harness.dispose);
    await harness.waitForStatus(ScannerStatus.ready);

    await harness.controller.capture();
    expect(harness.state.status, ScannerStatus.reviewingCrop);
    expect(crop.correctionInvocations, 0);
    expect(crop.discarded, isEmpty);
    expect(harness.state.cropDraft?.original.uri, _capturedPage.uri);

    harness.controller.updateCropCorner(
      DocumentCorner.topLeft,
      const NormalizedPoint(x: 0.1, y: 0.08),
    );
    harness.controller.rotateCropClockwise();
    await harness.controller.confirmCrop();

    expect(harness.state.status, ScannerStatus.ready);
    expect(harness.state.batch.pages, hasLength(1));
    expect(crop.correctionInvocations, 1);
    expect(crop.discarded, isNot(contains(_capturedPage.uri)));
    expect(crop.discarded, isEmpty);
    expect(harness.state.batch.pages.single.originalUri, _capturedPage.uri);
    expect(harness.state.batch.pages.single.hasOriginalProvenance, isTrue);
    expect(scanner.startInvocations, 2);
  });

  test('collects ordered pages and completes without invoking OCR', () async {
    final scanner = _FakeScannerRepository();
    final detection = _FakeDetectionRepository();
    final crop = _FakeCropRepository();
    final harness = _ScannerHarness(scanner, detection, crop);
    addTearDown(harness.dispose);
    await harness.waitForStatus(ScannerStatus.ready);

    await harness.controller.capture();
    await harness.controller.confirmCrop();
    await harness.controller.capture();
    await harness.controller.confirmCrop();

    expect(harness.state.batch.pages, hasLength(2));
    expect(harness.state.batch.pages.map((page) => page.uri), [
      Uri.parse('file:///crop-1.jpg'),
      Uri.parse('file:///crop-2.jpg'),
    ]);

    await harness.controller.finishSession();
    expect(harness.state.status, ScannerStatus.completed);
    expect(harness.state.batch.pages, hasLength(2));
  });

  test('retains order across 20 consecutive capture cycles', () async {
    final scanner = _FakeScannerRepository();
    final detection = _FakeDetectionRepository();
    final crop = _FakeCropRepository();
    final harness = _ScannerHarness(scanner, detection, crop);
    addTearDown(harness.dispose);
    await harness.waitForStatus(ScannerStatus.ready);

    for (var index = 0; index < 20; index += 1) {
      await harness.controller.capture();
      await harness.controller.confirmCrop();
    }

    expect(harness.state.batch.pages, hasLength(20));
    expect(
      harness.state.batch.pages.map((page) => page.uri),
      List.generate(20, (index) => Uri.parse('file:///crop-${index + 1}.jpg')),
    );
    expect(scanner.captureInvocations, 20);
    expect(scanner.startInvocations, 21);
  });

  test(
    'keeps crop review retryable when perspective correction fails',
    () async {
      final scanner = _FakeScannerRepository();
      final detection = _FakeDetectionRepository();
      const failure = ScannerFailure(
        kind: ScannerFailureKind.cropFailed,
        code: 'perspective_correction_failed',
      );
      final crop = _FakeCropRepository(correctionFailure: failure);
      final harness = _ScannerHarness(scanner, detection, crop);
      addTearDown(harness.dispose);
      await harness.waitForStatus(ScannerStatus.ready);

      await harness.controller.capture();
      expect(harness.state.status, ScannerStatus.reviewingCrop);

      await harness.controller.confirmCrop();

      expect(harness.state.status, ScannerStatus.reviewingCrop);
      expect(harness.state.failure, failure);
      expect(crop.discarded, isEmpty);
      expect(harness.state.cropDraft?.original.uri, _capturedPage.uri);
      expect(scanner.startInvocations, 1);
    },
  );

  test(
    'surfaces camera permission denial as a typed blocking failure',
    () async {
      final scanner = _FakeScannerRepository(
        startFailure: const ScannerFailure(
          kind: ScannerFailureKind.permissionDenied,
          code: 'camera_permission_denied',
        ),
      );
      final harness = _ScannerHarness(
        scanner,
        _FakeDetectionRepository(),
        _FakeCropRepository(),
      );
      addTearDown(harness.dispose);

      await harness.waitForStatus(ScannerStatus.error);

      expect(harness.state.failure?.kind, ScannerFailureKind.permissionDenied);
    },
  );

  test(
    'restores an interrupted scan batch after camera initialization',
    () async {
      final recoveredPage = PreparedPage(
        uri: Uri.parse('file:///recovered-crop.jpg'),
        source: CapturedPageSource.camera,
        createdAt: DateTime.utc(2026, 7, 25),
        imageSize: const DocumentImageSize(width: 2100, height: 2970),
        originalUri: Uri.parse('file:///recovered-original.jpg'),
        originalImageSize: const DocumentImageSize(width: 2400, height: 3200),
        cropCorners: _detectedCorners,
      );
      final harness = _ScannerHarness(
        _FakeScannerRepository(),
        _FakeDetectionRepository(),
        _FakeCropRepository(),
        recovery: _FakeRecoveryRepository(
          ScannerRecoverySnapshot(
            batch: ScanBatch(pages: [recoveredPage]),
            cropDraft: null,
          ),
        ),
      );
      addTearDown(harness.dispose);

      await harness.waitUntil(() => harness.state.batch.pages.isNotEmpty);

      expect(harness.state.status, ScannerStatus.ready);
      expect(harness.state.batch.pages.single.uri, recoveredPage.uri);
    },
  );
}

class _ScannerHarness {
  _ScannerHarness(
    ScannerRepository scanner,
    DocumentDetectionRepository detection,
    DocumentCropRepository crop, {
    ScannerRecoveryRepository? recovery,
  }) : container = ProviderContainer(
         overrides: [
           scannerRepositoryProvider.overrideWithValue(scanner),
           documentDetectionRepositoryProvider.overrideWithValue(detection),
           documentCropRepositoryProvider.overrideWithValue(crop),
           if (recovery != null)
             scannerRecoveryRepositoryProvider.overrideWithValue(recovery),
         ],
       ) {
    subscription = container.listen<ScannerState>(
      scannerControllerProvider,
      (_, _) {},
      fireImmediately: true,
    );
  }

  final ProviderContainer container;
  late final ProviderSubscription<ScannerState> subscription;

  ScannerController get controller {
    return container.read(scannerControllerProvider.notifier);
  }

  ScannerState get state => container.read(scannerControllerProvider);

  Future<void> waitForStatus(ScannerStatus status) {
    return waitUntil(() => state.status == status);
  }

  Future<void> waitUntil(bool Function() condition) async {
    for (var attempt = 0; attempt < 100; attempt += 1) {
      if (condition()) {
        return;
      }
      await Future<void>.delayed(Duration.zero);
    }
    fail('Scanner state did not reach the expected condition.');
  }

  void dispose() {
    subscription.close();
    container.dispose();
  }
}

final class _FakeRecoveryRepository implements ScannerRecoveryRepository {
  const _FakeRecoveryRepository(this.snapshot);

  final ScannerRecoverySnapshot? snapshot;

  @override
  Future<void> clear() async {}

  @override
  Future<ScannerRecoverySnapshot?> read({required int maximumPages}) async {
    return snapshot;
  }

  @override
  Future<void> save(ScannerRecoverySnapshot snapshot) async {}

  @override
  Future<CropReviewDraft> secureCropDraft(CropReviewDraft draft) async {
    return draft;
  }

  @override
  Future<PreparedPage> securePreparedPage(PreparedPage page) async {
    return page;
  }
}

class _FakeScannerRepository implements ScannerRepository {
  _FakeScannerRepository({this.startFailure});

  final ScannerFailure? startFailure;
  int startInvocations = 0;
  int pauseInvocations = 0;
  int recoveryInvocations = 0;
  int captureInvocations = 0;
  String? preferredCameraId;
  ScannerFlashMode flashMode = ScannerFlashMode.off;
  double zoom = 1;
  ScannerFocusPoint? focusPoint;

  @override
  Future<ScannerSession> start({String? preferredCameraId}) async {
    startInvocations += 1;
    this.preferredCameraId = preferredCameraId;
    final failure = startFailure;
    if (failure != null) {
      throw failure;
    }
    final activeCamera = preferredCameraId == _frontCamera.id
        ? _frontCamera
        : _backCamera;
    return _session(activeCamera: activeCamera);
  }

  @override
  Future<void> pause() async {
    pauseInvocations += 1;
  }

  @override
  Future<void> setFlashMode(ScannerFlashMode mode) async {
    flashMode = mode;
  }

  @override
  Future<void> setZoom(double zoom) async {
    this.zoom = zoom;
  }

  @override
  Future<void> focusAt(ScannerFocusPoint point) async {
    focusPoint = point;
  }

  @override
  Future<CapturedPage> capturePage() async {
    captureInvocations += 1;
    return _capturedPage;
  }

  @override
  Future<CapturedPage?> importPage() async {
    return CapturedPage(
      uri: Uri.parse('file:///gallery-page.jpg'),
      source: CapturedPageSource.gallery,
      createdAt: DateTime.utc(2026),
    );
  }

  @override
  Future<CapturedPage?> recoverInterruptedImport() async {
    recoveryInvocations += 1;
    return null;
  }

  @override
  Future<void> dispose() async {}
}

class _FakeDetectionRepository implements DocumentDetectionRepository {
  final StreamController<DocumentDetection> _controller =
      StreamController<DocumentDetection>.broadcast();

  int startInvocations = 0;
  int stopInvocations = 0;

  void emit(DocumentDetection detection) {
    _controller.add(detection);
  }

  @override
  Stream<DocumentDetection> get liveDetections => _controller.stream;

  @override
  Future<void> startLiveDetection() async {
    startInvocations += 1;
  }

  @override
  Future<void> stopLiveDetection() async {
    stopInvocations += 1;
  }

  @override
  Future<DetectedDocument> detectCapturedDocument(CapturedPage page) async {
    return DetectedDocument(
      detection: DocumentDetection(
        corners: _detectedCorners,
        confidence: 0.82,
        observedAt: page.createdAt,
      ),
      imageSize: const DocumentImageSize(width: 2400, height: 3200),
      previewBytes: Uint8List.fromList([1, 2, 3]),
    );
  }

  @override
  Future<void> dispose() async {
    await _controller.close();
  }
}

class _FakeCropRepository implements DocumentCropRepository {
  _FakeCropRepository({this.correctionFailure});

  final ScannerFailure? correctionFailure;
  int correctionInvocations = 0;
  final List<Uri> discarded = [];

  @override
  Future<PreparedPage> correctPerspective({
    required CapturedPage original,
    required DocumentCorners corners,
    required int quarterTurns,
  }) async {
    correctionInvocations += 1;
    final failure = correctionFailure;
    if (failure != null) {
      throw failure;
    }
    return PreparedPage(
      uri: Uri.parse('file:///crop-$correctionInvocations.jpg'),
      source: original.source,
      createdAt: DateTime.utc(2026),
      imageSize: quarterTurns.isOdd
          ? const DocumentImageSize(width: 3200, height: 2400)
          : const DocumentImageSize(width: 2400, height: 3200),
    );
  }

  @override
  Future<void> discardAsset(Uri uri) async {
    discarded.add(uri);
  }
}

final _capturedPage = CapturedPage(
  uri: Uri.parse('file:///camera-page.jpg'),
  source: CapturedPageSource.camera,
  createdAt: DateTime.utc(2026),
);

const _detectedCorners = DocumentCorners(
  topLeft: NormalizedPoint(x: 0.08, y: 0.06),
  topRight: NormalizedPoint(x: 0.92, y: 0.06),
  bottomRight: NormalizedPoint(x: 0.92, y: 0.94),
  bottomLeft: NormalizedPoint(x: 0.08, y: 0.94),
);

const _backCamera = ScannerCamera(
  id: 'back',
  lensDirection: ScannerLensDirection.back,
  sensorOrientation: 90,
);

const _frontCamera = ScannerCamera(
  id: 'front',
  lensDirection: ScannerLensDirection.front,
  sensorOrientation: 270,
);

ScannerSession _session({required ScannerCamera activeCamera}) {
  return ScannerSession(
    cameras: const [_backCamera, _frontCamera],
    activeCamera: activeCamera,
    minimumZoom: 1,
    maximumZoom: 5,
    zoom: 1,
    flashMode: ScannerFlashMode.off,
    flashAvailable: activeCamera.lensDirection == ScannerLensDirection.back,
    focusPointSupported: true,
    previewAspectRatio: 4 / 3,
  );
}
