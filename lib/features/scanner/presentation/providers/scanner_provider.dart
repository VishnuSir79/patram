import 'dart:async';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:patram/core/diagnostics/pipeline_timing.dart';
import 'package:patram/core/security/secure_storage.dart';
import 'package:patram/features/scanner/data/datasources/camera_data_source.dart';
import 'package:patram/features/scanner/data/datasources/camera_plugin_data_source.dart';
import 'package:patram/features/scanner/data/datasources/document_crop_engine.dart';
import 'package:patram/features/scanner/data/datasources/document_detection_engine.dart';
import 'package:patram/features/scanner/data/datasources/gallery_data_source.dart';
import 'package:patram/features/scanner/data/datasources/opencv_document_engine.dart';
import 'package:patram/features/scanner/data/repositories/document_crop_repository_impl.dart';
import 'package:patram/features/scanner/data/repositories/document_detection_repository_impl.dart';
import 'package:patram/features/scanner/data/repositories/encrypted_scanner_recovery_repository.dart';
import 'package:patram/features/scanner/data/repositories/scanner_repository_impl.dart';
import 'package:patram/features/scanner/domain/entities/captured_page.dart';
import 'package:patram/features/scanner/domain/entities/document_detection.dart';
import 'package:patram/features/scanner/domain/entities/document_geometry.dart';
import 'package:patram/features/scanner/domain/entities/prepared_page.dart';
import 'package:patram/features/scanner/domain/entities/scanner_controls.dart';
import 'package:patram/features/scanner/domain/entities/scanner_failure.dart';
import 'package:patram/features/scanner/domain/repositories/document_crop_repository.dart';
import 'package:patram/features/scanner/domain/repositories/document_detection_repository.dart';
import 'package:patram/features/scanner/domain/repositories/scanner_recovery_repository.dart';
import 'package:patram/features/scanner/domain/repositories/scanner_repository.dart';
import 'package:patram/features/scanner/domain/usecases/capture_page.dart';
import 'package:patram/features/scanner/domain/usecases/control_document_detection.dart';
import 'package:patram/features/scanner/domain/usecases/control_scanner.dart';
import 'package:patram/features/scanner/domain/usecases/import_page.dart';
import 'package:patram/features/scanner/domain/usecases/process_document.dart';
import 'package:patram/features/scanner/domain/usecases/start_scanner.dart';
import 'package:patram/features/scanner/presentation/providers/scanner_state.dart';

final _cameraDataSourceProvider = Provider.autoDispose<CameraDataSource>((ref) {
  return CameraPluginDataSource();
});

/// Maximum pages accepted by the current scanner route.
final scannerPageLimitProvider = Provider<int>((ref) {
  return ScanBatch.absoluteMaximumPages;
});

final scannerRecoveryScopeProvider = Provider<String>((ref) => 'document');

final scannerRecoveryRepositoryProvider =
    Provider.autoDispose<ScannerRecoveryRepository>((ref) {
      return EncryptedScannerRecoveryRepository(
        ref.watch(secureStorageProvider),
        ref.watch(scannerRecoveryScopeProvider),
      );
    });

final _galleryDataSourceProvider = Provider.autoDispose<GalleryDataSource>((
  ref,
) {
  return ImagePickerGalleryDataSource();
});

final _documentEngineProvider = Provider.autoDispose<OpenCvDocumentEngine>((
  ref,
) {
  return const OpenCvDocumentEngine();
});

final _detectionEngineProvider = Provider.autoDispose<DocumentDetectionEngine>((
  ref,
) {
  return ref.watch(_documentEngineProvider);
});

final _cropEngineProvider = Provider.autoDispose<DocumentCropEngine>((ref) {
  return ref.watch(_documentEngineProvider);
});

/// Abstract scanner repository binding that tests may override.
final scannerRepositoryProvider = Provider.autoDispose<ScannerRepository>((
  ref,
) {
  return ScannerRepositoryImpl(
    ref.watch(_cameraDataSourceProvider),
    ref.watch(_galleryDataSourceProvider),
    DateTime.now,
  );
});

/// Replaceable document-detection binding that tests may override.
final documentDetectionRepositoryProvider =
    Provider.autoDispose<DocumentDetectionRepository>((ref) {
      return DocumentDetectionRepositoryImpl(
        ref.watch(_cameraDataSourceProvider),
        ref.watch(_detectionEngineProvider),
      );
    });

/// Replaceable perspective-correction binding that tests may override.
final documentCropRepositoryProvider =
    Provider.autoDispose<DocumentCropRepository>((ref) {
      return DocumentCropRepositoryImpl(
        ref.watch(_cropEngineProvider),
        DateTime.now,
      );
    });

/// Scanner application controller and immutable state.
final scannerControllerProvider =
    NotifierProvider.autoDispose<ScannerController, ScannerState>(
      ScannerController.new,
    );

/// Rendering-only access to the active plugin preview controller.
///
/// Business operations remain available only through [scannerControllerProvider].
final scannerPreviewControllerProvider =
    Provider.autoDispose<CameraController?>((ref) {
      ref.watch(
        scannerControllerProvider.select((state) => state.previewRevision),
      );
      return ref.read(_cameraDataSourceProvider).previewController;
    });

/// Coordinates scanner, detection, crop, and lifecycle use cases outside widgets.
final class ScannerController extends Notifier<ScannerState> {
  late final ScannerRepository _scannerRepository;
  late final DocumentDetectionRepository _detectionRepository;
  late final ScannerRecoveryRepository _recoveryRepository;
  late final StartScanner _startScanner;
  late final PauseScanner _pauseScanner;
  late final CapturePage _capturePage;
  late final ImportPage _importPage;
  late final RecoverInterruptedImport _recoverInterruptedImport;
  late final SwitchScannerCamera _switchCamera;
  late final ToggleScannerFlash _toggleFlash;
  late final SetScannerZoom _setZoom;
  late final FocusScannerAtPoint _focusAtPoint;
  late final StartLiveDocumentDetection _startLiveDetection;
  late final StopLiveDocumentDetection _stopLiveDetection;
  late final CreateCropReview _createCropReview;
  late final ConfirmCropReview _confirmCropReview;
  late final DiscardCropReview _discardCropReview;
  late final DiscardScannerAsset _discardScannerAsset;
  late final StreamSubscription<DocumentDetection> _detectionSubscription;

  bool _controlOperationActive = false;
  bool _externalPickerActive = false;
  bool _lifecycleTransitionActive = false;
  double? _zoomGestureStart;
  double? _pendingZoom;
  bool _zoomWriteActive = false;
  Timer? _autoCaptureTimer;
  DocumentCorners? _autoCaptureAnchor;
  var _stableDetectionFrames = 0;

  static const _autoCaptureStart = 3;
  static const _stableFrameRequirement = 3;
  static const _maximumStableCornerMovement = 0.025;
  static const _maximumDetectionAge = Duration(milliseconds: 1200);

  @override
  ScannerState build() {
    _scannerRepository = ref.watch(scannerRepositoryProvider);
    _detectionRepository = ref.watch(documentDetectionRepositoryProvider);
    _recoveryRepository = ref.watch(scannerRecoveryRepositoryProvider);
    final cropRepository = ref.watch(documentCropRepositoryProvider);
    _startScanner = StartScanner(_scannerRepository);
    _pauseScanner = PauseScanner(_scannerRepository);
    _capturePage = CapturePage(_scannerRepository);
    _importPage = ImportPage(_scannerRepository);
    _recoverInterruptedImport = RecoverInterruptedImport(_scannerRepository);
    _switchCamera = SwitchScannerCamera(_scannerRepository);
    _toggleFlash = ToggleScannerFlash(_scannerRepository);
    _setZoom = SetScannerZoom(_scannerRepository);
    _focusAtPoint = FocusScannerAtPoint(_scannerRepository);
    _startLiveDetection = StartLiveDocumentDetection(_detectionRepository);
    _stopLiveDetection = StopLiveDocumentDetection(_detectionRepository);
    _createCropReview = CreateCropReview(_detectionRepository);
    _confirmCropReview = ConfirmCropReview(cropRepository);
    _discardCropReview = DiscardCropReview(cropRepository);
    _discardScannerAsset = DiscardScannerAsset(cropRepository);
    _detectionSubscription = ObserveDocumentDetections(
      _detectionRepository,
    )().listen(_handleDetection);

    ref.onDispose(() {
      _autoCaptureTimer?.cancel();
      unawaited(_detectionSubscription.cancel());
      unawaited(_disposeResources());
    });
    unawaited(Future<void>.microtask(_initializeWithRecovery));
    return ScannerState.initial(
      maximumPages: ref.watch(scannerPageLimitProvider),
    );
  }

  /// Starts the scanner and recovers a system-picker result when present.
  Future<void> initialize({String? preferredCameraId}) async {
    _cancelAutoCapture();
    state = state.copyWith(
      status: ScannerStatus.initializing,
      failure: null,
      liveDetection: null,
    );

    CapturedPage? recoveredPage;
    ScannerFailure? recoveryFailure;
    try {
      recoveredPage = await _recoverInterruptedImport();
    } on ScannerFailure catch (failure) {
      recoveryFailure = failure;
    }

    try {
      final session = await _startScanner(preferredCameraId: preferredCameraId);
      if (!ref.mounted) {
        return;
      }
      state = state.copyWith(
        status: ScannerStatus.ready,
        session: session,
        cropDraft: null,
        failure: recoveryFailure,
        previewRevision: state.previewRevision + 1,
      );
      await _startDetectionSafely();
      if (recoveredPage != null && ref.mounted) {
        await _beginCropReview(recoveredPage);
      }
    } on ScannerFailure catch (failure) {
      if (!ref.mounted) {
        return;
      }
      state = state.copyWith(status: ScannerStatus.error, failure: failure);
    }
  }

  /// Retries camera acquisition after a visible failure.
  Future<void> retry() {
    return initialize(preferredCameraId: state.session?.activeCamera.id);
  }

  /// Captures and automatically prepares one original high-resolution page.
  Future<void> capture() async {
    if (!state.controlsEnabled) {
      return;
    }
    _cancelAutoCapture();
    state = state.copyWith(
      status: ScannerStatus.capturing,
      failure: null,
      autoCaptureCountdown: null,
    );
    try {
      await PipelineTiming.measure<void>(
        'scanner.capture.stop_live_detection',
        _stopLiveDetection.call,
      );
      final page = await PipelineTiming.measure(
        'scanner.capture.camera_capture',
        _capturePage.call,
      );
      await PipelineTiming.measure<void>(
        'scanner.capture.prepare_crop_review',
        () => _beginCropReview(page, detectionAlreadyStopped: true),
      );
    } on ScannerFailure catch (failure) {
      await _recoverCameraAfterFailure(failure);
    }
  }

  /// Opens the system picker after releasing camera hardware.
  Future<void> importFromGallery() async {
    final session = state.session;
    if (!state.controlsEnabled || session == null) {
      return;
    }

    _cancelAutoCapture();
    _externalPickerActive = true;
    state = state.copyWith(status: ScannerStatus.importing, failure: null);
    await _stopDetectionSafely();
    await _pauseScannerSafely();
    if (!ref.mounted) {
      return;
    }
    state = state.copyWith(previewRevision: state.previewRevision + 1);

    CapturedPage? importedPage;
    ScannerFailure? importFailure;
    try {
      importedPage = await _importPage();
    } on ScannerFailure catch (failure) {
      importFailure = failure;
    } finally {
      _externalPickerActive = false;
    }

    if (!ref.mounted) {
      return;
    }
    if (importedPage != null) {
      try {
        await _beginCropReview(
          importedPage,
          detectionAlreadyStopped: true,
          cameraAlreadyPaused: true,
        );
      } on ScannerFailure catch (failure) {
        await _recoverCameraAfterFailure(failure);
      }
      return;
    }
    await _resumeCamera(failure: importFailure);
  }

  /// Moves one crop corner from drag, keyboard, or accessibility input.
  void updateCropCorner(DocumentCorner corner, NormalizedPoint point) {
    final draft = state.cropDraft;
    if (state.status != ScannerStatus.reviewingCrop || draft == null) {
      return;
    }
    state = state.copyWith(cropDraft: draft.updateCorner(corner, point));
    _persistLater(state.batch, state.cropDraft);
  }

  /// Rotates the retained original and its crop proposal clockwise.
  void rotateCropClockwise() {
    final draft = state.cropDraft;
    if (state.status != ScannerStatus.reviewingCrop || draft == null) {
      return;
    }
    state = state.copyWith(cropDraft: draft.rotateClockwise());
    _persistLater(state.batch, state.cropDraft);
  }

  /// Discards the original and returns to live capture.
  Future<void> retakeCrop() async {
    final draft = state.cropDraft;
    if (state.status != ScannerStatus.reviewingCrop || draft == null) {
      return;
    }
    state = state.copyWith(status: ScannerStatus.processing, failure: null);
    try {
      await _discardCropReview(draft);
      _persistLater(state.batch, null);
      if (!ref.mounted) {
        return;
      }
      await _resumeCamera();
    } on ScannerFailure catch (failure) {
      if (!ref.mounted) {
        return;
      }
      state = state.copyWith(
        status: ScannerStatus.reviewingCrop,
        failure: failure,
      );
    }
  }

  /// Confirms the crop, retires the original, and appends the flattened page.
  Future<void> confirmCrop() async {
    final draft = state.cropDraft;
    if (state.status != ScannerStatus.reviewingCrop ||
        draft == null ||
        !draft.canConfirm) {
      return;
    }
    state = state.copyWith(status: ScannerStatus.confirmingCrop, failure: null);
    try {
      final confirmed = await PipelineTiming.measure(
        'scanner.crop.confirm',
        () => _confirmCropReview(draft),
      );
      final page = await PipelineTiming.measure(
        'scanner.page.secure',
        () => _recoveryRepository.securePreparedPage(confirmed),
      );
      if (!ref.mounted) {
        return;
      }
      final batch = state.batch.add(page);
      await PipelineTiming.measure<void>(
        'scanner.page.persist_recovery',
        () => _recoveryRepository.save(
          ScannerRecoverySnapshot(batch: batch, cropDraft: null),
        ),
        pageCount: batch.pages.length,
      );
      if (!batch.canAddPage) {
        state = state.copyWith(
          status: ScannerStatus.pageLimitReached,
          batch: batch,
          cropDraft: null,
        );
        return;
      }
      await PipelineTiming.measure<void>(
        'scanner.page.resume_camera',
        () => _resumeCamera(batch: batch),
        pageCount: batch.pages.length,
      );
    } on ScannerFailure catch (failure) {
      if (!ref.mounted) {
        return;
      }
      state = state.copyWith(
        status: ScannerStatus.reviewingCrop,
        failure: failure,
      );
    }
  }

  /// Completes the ordered multi-page capture session without invoking OCR.
  Future<void> finishSession() async {
    if (!state.canFinish ||
        (state.status != ScannerStatus.ready &&
            state.status != ScannerStatus.pageLimitReached)) {
      return;
    }
    _cancelAutoCapture();
    await PipelineTiming.measure<void>(
      'scanner.session.stop_live_detection',
      _stopDetectionSafely,
      pageCount: state.batch.pages.length,
    );
    await PipelineTiming.measure<void>(
      'scanner.session.pause_camera',
      _pauseScannerSafely,
      pageCount: state.batch.pages.length,
    );
    if (ref.mounted) {
      state = state.copyWith(
        status: ScannerStatus.completed,
        liveDetection: null,
        previewRevision: state.previewRevision + 1,
      );
    }
  }

  Future<void> clearRecovery() {
    return PipelineTiming.measure<void>(
      'scanner.session.clear_recovery',
      _recoveryRepository.clear,
      pageCount: state.batch.pages.length,
    );
  }

  /// Toggles continuous flash when supported by the active camera.
  Future<void> toggleFlash() async {
    final session = state.session;
    if (!state.controlsEnabled ||
        session == null ||
        !session.flashAvailable ||
        _controlOperationActive) {
      return;
    }

    _cancelAutoCapture();
    _controlOperationActive = true;
    try {
      final flashMode = await _toggleFlash(session.flashMode);
      if (!ref.mounted) {
        return;
      }
      state = state.copyWith(
        session: session.copyWith(flashMode: flashMode),
        failure: null,
      );
    } on ScannerFailure catch (failure) {
      if (!ref.mounted) {
        return;
      }
      state = state.copyWith(
        session: session.copyWith(flashAvailable: false),
        failure: failure,
      );
    } finally {
      _controlOperationActive = false;
    }
  }

  /// Switches between available physical cameras.
  Future<void> switchCamera() async {
    final session = state.session;
    if (!state.controlsEnabled ||
        session == null ||
        session.cameras.length < 2 ||
        _controlOperationActive) {
      return;
    }

    _cancelAutoCapture();
    _controlOperationActive = true;
    state = state.copyWith(status: ScannerStatus.initializing, failure: null);
    try {
      await _stopDetectionSafely();
      final nextSession = await _switchCamera(session);
      if (!ref.mounted) {
        return;
      }
      state = state.copyWith(
        status: ScannerStatus.ready,
        session: nextSession,
        focusPoint: null,
        liveDetection: null,
        previewRevision: state.previewRevision + 1,
      );
      await _startDetectionSafely();
    } on ScannerFailure catch (failure) {
      if (!ref.mounted) {
        return;
      }
      state = state.copyWith(status: ScannerStatus.error, failure: failure);
    } finally {
      _controlOperationActive = false;
    }
  }

  /// Records the zoom level at the start of a pinch gesture.
  void beginZoomGesture() {
    _cancelAutoCapture();
    _zoomGestureStart = state.session?.zoom;
  }

  /// Applies the latest pinch scale without issuing overlapping platform calls.
  void updateZoomGesture(double scale) {
    final session = state.session;
    final gestureStart = _zoomGestureStart;
    if (!state.controlsEnabled || session == null || gestureStart == null) {
      return;
    }

    final requested = (gestureStart * scale).clamp(
      session.minimumZoom,
      session.maximumZoom,
    );
    _pendingZoom = requested;
    if (!_zoomWriteActive) {
      unawaited(_flushZoom());
    }
  }

  /// Ends the active pinch gesture.
  void endZoomGesture() {
    _zoomGestureStart = null;
  }

  /// Requests point focus at normalized preview coordinates.
  Future<void> focusAt(ScannerFocusPoint point) async {
    final session = state.session;
    if (!state.controlsEnabled ||
        session == null ||
        !session.focusPointSupported ||
        _controlOperationActive) {
      return;
    }

    _cancelAutoCapture();
    _controlOperationActive = true;
    state = state.copyWith(focusPoint: point, failure: null);
    try {
      await _focusAtPoint(point);
    } on ScannerFailure catch (failure) {
      if (ref.mounted) {
        state = state.copyWith(failure: failure);
      }
    } finally {
      _controlOperationActive = false;
    }
  }

  /// Handles camera acquisition and release across Android lifecycle changes.
  Future<void> handleLifecycleState(AppLifecycleState lifecycleState) async {
    if (_externalPickerActive || _lifecycleTransitionActive) {
      return;
    }
    if (lifecycleState == AppLifecycleState.resumed) {
      try {
        final recovered = await _recoveryRepository.read(
          maximumPages: state.batch.maximumPages,
        );
        if (recovered != null && ref.mounted) {
          state = state.copyWith(
            batch: recovered.batch,
            cropDraft: recovered.cropDraft,
            status: recovered.cropDraft == null
                ? state.status
                : ScannerStatus.reviewingCrop,
          );
          if (recovered.cropDraft != null) {
            return;
          }
        }
      } on Object {
        return;
      }
    }
    if (state.status == ScannerStatus.reviewingCrop ||
        state.status == ScannerStatus.processing ||
        state.status == ScannerStatus.confirmingCrop ||
        state.status == ScannerStatus.pageLimitReached ||
        state.status == ScannerStatus.completed) {
      return;
    }

    switch (lifecycleState) {
      case AppLifecycleState.resumed:
        if (state.status == ScannerStatus.suspended) {
          _lifecycleTransitionActive = true;
          try {
            await initialize(preferredCameraId: state.session?.activeCamera.id);
          } finally {
            _lifecycleTransitionActive = false;
          }
        }
      case AppLifecycleState.inactive ||
          AppLifecycleState.hidden ||
          AppLifecycleState.paused ||
          AppLifecycleState.detached:
        if (state.status == ScannerStatus.ready) {
          _cancelAutoCapture();
          _lifecycleTransitionActive = true;
          try {
            await _stopDetectionSafely();
            await _pauseScannerSafely();
            if (ref.mounted) {
              state = state.copyWith(
                status: ScannerStatus.suspended,
                liveDetection: null,
                previewRevision: state.previewRevision + 1,
              );
            }
          } finally {
            _lifecycleTransitionActive = false;
          }
        }
    }
  }

  /// Clears a non-blocking operation notice.
  void clearFailure() {
    state = state.copyWith(failure: null);
  }

  Future<void> _beginCropReview(
    CapturedPage page, {
    bool detectionAlreadyStopped = false,
    bool cameraAlreadyPaused = false,
  }) async {
    if (!detectionAlreadyStopped) {
      await PipelineTiming.measure<void>(
        'scanner.crop.stop_live_detection',
        _stopDetectionSafely,
      );
    }
    if (!cameraAlreadyPaused) {
      await PipelineTiming.measure<void>(
        'scanner.crop.pause_camera',
        _pauseScannerSafely,
      );
    }
    if (!ref.mounted) {
      await _discardScannerAssetSafely(page.uri);
      return;
    }
    state = state.copyWith(
      status: ScannerStatus.processing,
      liveDetection: null,
      previewRevision: state.previewRevision + 1,
    );
    late final CropReviewDraft draft;
    try {
      final created = await PipelineTiming.measure(
        'scanner.crop.create_review',
        () => _createCropReview(page),
      );
      draft = await PipelineTiming.measure(
        'scanner.crop.secure_draft',
        () => _recoveryRepository.secureCropDraft(created),
      );
      await PipelineTiming.measure<void>(
        'scanner.crop.persist_recovery',
        () => _recoveryRepository.save(
          ScannerRecoverySnapshot(batch: state.batch, cropDraft: draft),
        ),
        pageCount: state.batch.pages.length,
      );
    } on ScannerFailure {
      await _discardScannerAssetSafely(page.uri);
      rethrow;
    }
    if (!ref.mounted) {
      await _discardCropReviewSafely(draft);
      return;
    }
    state = state.copyWith(
      status: ScannerStatus.reviewingCrop,
      cropDraft: draft,
      failure: null,
    );
  }

  Future<void> _resumeCamera({
    ScanBatch? batch,
    ScannerFailure? failure,
  }) async {
    final session = await _startScanner(
      preferredCameraId: state.session?.activeCamera.id,
    );
    if (!ref.mounted) {
      return;
    }
    state = state.copyWith(
      status: ScannerStatus.ready,
      session: session,
      cropDraft: null,
      batch: batch,
      focusPoint: null,
      liveDetection: null,
      failure: failure,
      previewRevision: state.previewRevision + 1,
    );
    await _startDetectionSafely();
  }

  Future<void> _recoverCameraAfterFailure(ScannerFailure failure) async {
    if (!ref.mounted) {
      return;
    }
    try {
      await _resumeCamera(failure: failure);
    } on ScannerFailure catch (resumeFailure) {
      if (ref.mounted) {
        state = state.copyWith(
          status: ScannerStatus.error,
          failure: resumeFailure,
        );
      }
    }
  }

  Future<void> _discardScannerAssetSafely(Uri uri) async {
    try {
      await _discardScannerAsset(uri);
    } on ScannerFailure {
      return;
    }
  }

  Future<void> _discardCropReviewSafely(CropReviewDraft draft) async {
    try {
      await _discardCropReview(draft);
    } on ScannerFailure {
      return;
    }
  }

  Future<void> _startDetectionSafely() async {
    try {
      await _startLiveDetection();
    } on Object {
      if (ref.mounted) {
        state = state.copyWith(
          failure: const ScannerFailure(
            kind: ScannerFailureKind.detectionFailed,
            code: 'live_document_detection_unavailable',
          ),
        );
      }
    }
  }

  Future<void> _stopDetectionSafely() async {
    try {
      await _stopLiveDetection();
    } on Object {
      return;
    }
  }

  Future<void> _pauseScannerSafely() async {
    try {
      await _pauseScanner();
    } on ScannerFailure {
      return;
    }
  }

  Future<void> _flushZoom() async {
    _zoomWriteActive = true;
    try {
      while (_pendingZoom != null) {
        final zoom = _pendingZoom!;
        _pendingZoom = null;
        try {
          final session = state.session;
          if (session != null) {
            final applied = await _setZoom(session, zoom);
            final current = state.session;
            if (ref.mounted && current != null) {
              state = state.copyWith(session: current.copyWith(zoom: applied));
            }
          }
        } on ScannerFailure catch (failure) {
          if (ref.mounted) {
            state = state.copyWith(failure: failure);
          }
          _pendingZoom = null;
        }
      }
    } finally {
      _zoomWriteActive = false;
    }
  }

  void _handleDetection(DocumentDetection detection) {
    if (!ref.mounted || state.status != ScannerStatus.ready) {
      return;
    }
    state = state.copyWith(liveDetection: detection);
    final corners = detection.corners;
    if (detection.strength != DetectionStrength.strong || corners == null) {
      _cancelAutoCapture();
      return;
    }

    final anchor = _autoCaptureAnchor;
    if (anchor == null ||
        _maximumCornerMovement(anchor, corners) >
            _maximumStableCornerMovement) {
      _autoCaptureAnchor = corners;
      _stableDetectionFrames = 1;
      if (_autoCaptureTimer != null) {
        _cancelAutoCapture(resetAnchor: false);
      }
      return;
    }

    _autoCaptureAnchor = corners;
    _stableDetectionFrames += 1;
    if (_stableDetectionFrames >= _stableFrameRequirement &&
        _autoCaptureTimer == null) {
      _startAutoCapture();
    }
  }

  void _startAutoCapture() {
    if (!state.controlsEnabled || _autoCaptureTimer != null) {
      return;
    }
    state = state.copyWith(autoCaptureCountdown: _autoCaptureStart);
    _autoCaptureTimer = Timer.periodic(const Duration(milliseconds: 700), (
      timer,
    ) {
      if (!ref.mounted || !state.controlsEnabled) {
        _cancelAutoCapture();
        return;
      }
      final detection = state.liveDetection;
      if (detection == null ||
          DateTime.now().toUtc().difference(detection.observedAt.toUtc()) >
              _maximumDetectionAge) {
        _cancelAutoCapture();
        return;
      }
      final remaining = state.autoCaptureCountdown;
      if (remaining == null) {
        _cancelAutoCapture();
        return;
      }
      if (remaining > 1) {
        state = state.copyWith(autoCaptureCountdown: remaining - 1);
        return;
      }
      _cancelAutoCapture();
      unawaited(capture());
    });
  }

  void _cancelAutoCapture({bool resetAnchor = true}) {
    _autoCaptureTimer?.cancel();
    _autoCaptureTimer = null;
    if (resetAnchor) {
      _autoCaptureAnchor = null;
      _stableDetectionFrames = 0;
    }
    if (ref.mounted && state.autoCaptureCountdown != null) {
      state = state.copyWith(autoCaptureCountdown: null);
    }
  }

  double _maximumCornerMovement(
    DocumentCorners previous,
    DocumentCorners current,
  ) {
    var maximum = 0.0;
    for (var index = 0; index < previous.points.length; index += 1) {
      final before = previous.points[index];
      final after = current.points[index];
      final distance = math.sqrt(
        math.pow(after.x - before.x, 2) + math.pow(after.y - before.y, 2),
      );
      maximum = math.max(maximum, distance);
    }
    return maximum;
  }

  Future<void> _disposeResources() async {
    await _detectionRepository.dispose();
    await _scannerRepository.dispose();
  }

  Future<void> _initializeWithRecovery() async {
    ScannerRecoverySnapshot? recovered;
    try {
      recovered = await _recoveryRepository.read(
        maximumPages: ref.read(scannerPageLimitProvider),
      );
    } on Object {
      recovered = null;
    }
    await initialize();
    if (!ref.mounted || recovered == null) {
      return;
    }
    if (recovered.cropDraft != null) {
      await _stopDetectionSafely();
      await _pauseScannerSafely();
      if (!ref.mounted) {
        return;
      }
      state = state.copyWith(
        status: ScannerStatus.reviewingCrop,
        batch: recovered.batch,
        cropDraft: recovered.cropDraft,
        liveDetection: null,
        previewRevision: state.previewRevision + 1,
      );
      return;
    }
    state = state.copyWith(batch: recovered.batch);
  }

  void _persistLater(ScanBatch batch, CropReviewDraft? cropDraft) {
    unawaited(
      _recoveryRepository
          .save(ScannerRecoverySnapshot(batch: batch, cropDraft: cropDraft))
          .onError((_, _) {
            return;
          }),
    );
  }
}
