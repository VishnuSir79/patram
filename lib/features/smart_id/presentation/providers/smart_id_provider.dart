import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:patram/core/security/secure_storage.dart';
import 'package:patram/features/document_session/domain/entities/session_image.dart';
import 'package:patram/features/document_session/presentation/providers/document_session_provider.dart';
import 'package:patram/features/image_enhancement/presentation/providers/image_enhancement_provider.dart';
import 'package:patram/features/premium/domain/entities/premium_entitlement.dart';
import 'package:patram/features/premium/domain/repositories/premium_access_repository.dart';
import 'package:patram/features/premium/presentation/providers/premium_provider.dart';
import 'package:patram/features/scanner/domain/entities/captured_page.dart';
import 'package:patram/features/scanner/domain/entities/document_detection.dart';
import 'package:patram/features/scanner/domain/entities/document_geometry.dart';
import 'package:patram/features/scanner/domain/entities/prepared_page.dart';
import 'package:patram/features/scanner/presentation/providers/scanner_provider.dart';
import 'package:patram/features/smart_id/data/datasources/isolate_smart_id_composition_data_source.dart';
import 'package:patram/features/smart_id/data/datasources/smart_id_composition_data_source.dart';
import 'package:patram/features/smart_id/data/repositories/encrypted_smart_id_recovery_repository.dart';
import 'package:patram/features/smart_id/data/repositories/memory_smart_id_session_repository.dart';
import 'package:patram/features/smart_id/data/repositories/smart_id_composition_repository_impl.dart';
import 'package:patram/features/smart_id/data/repositories/smart_id_processing_repository_impl.dart';
import 'package:patram/features/smart_id/domain/entities/smart_id_document.dart';
import 'package:patram/features/smart_id/domain/entities/smart_id_failure.dart';
import 'package:patram/features/smart_id/domain/entities/smart_id_layout.dart';
import 'package:patram/features/smart_id/domain/repositories/smart_id_composition_repository.dart';
import 'package:patram/features/smart_id/domain/repositories/smart_id_processing_repository.dart';
import 'package:patram/features/smart_id/domain/repositories/smart_id_recovery_repository.dart';
import 'package:patram/features/smart_id/domain/repositories/smart_id_session_repository.dart';
import 'package:patram/features/smart_id/domain/usecases/compose_smart_id.dart';
import 'package:patram/features/smart_id/domain/usecases/edit_smart_id_side.dart';
import 'package:patram/features/smart_id/domain/usecases/manage_smart_id_session.dart';
import 'package:patram/features/smart_id/presentation/providers/smart_id_state.dart';

/// Active Smart ID draft repository.
final smartIdSessionRepositoryProvider = Provider<SmartIdSessionRepository>((
  ref,
) {
  return MemorySmartIdSessionRepository();
});

final smartIdRecoveryRepositoryProvider = Provider<SmartIdRecoveryRepository>((
  ref,
) {
  return EncryptedSmartIdRecoveryRepository(ref.watch(secureStorageProvider));
});

/// Low-level background A4 compositor.
final smartIdCompositionDataSourceProvider =
    Provider<SmartIdCompositionDataSource>((ref) {
      return const IsolateSmartIdCompositionDataSource();
    });

/// Replaceable Smart ID composition repository.
final smartIdCompositionRepositoryProvider =
    Provider<SmartIdCompositionRepository>((ref) {
      return SmartIdCompositionRepositoryImpl(
        ref.watch(smartIdCompositionDataSourceProvider),
        DateTime.now,
      );
    });

/// Adapter over existing crop, lazy-preview, and enhancement repositories.
final smartIdProcessingRepositoryProvider =
    Provider<SmartIdProcessingRepository>((ref) {
      return SmartIdProcessingRepositoryImpl(
        ref.watch(documentCropRepositoryProvider),
        ref.watch(sessionImageRepositoryProvider),
        ref.watch(imageEnhancementRepositoryProvider),
      );
    });

/// UTC Smart ID clock binding.
final smartIdClockProvider = Provider<DateTime Function()>((ref) {
  return DateTime.now;
});

/// Collision-resistant Smart ID identity binding.
final smartIdIdFactoryProvider = Provider<String Function()>((ref) {
  final random = Random.secure();
  return () {
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    return bytes.map((value) => value.toRadixString(16).padLeft(2, '0')).join();
  };
});

/// Long-lived Smart ID workflow controller.
final smartIdControllerProvider =
    NotifierProvider<SmartIdController, SmartIdState>(SmartIdController.new);

/// Coordinates side capture, reversible edits, A4 composition, and handoff.
final class SmartIdController extends Notifier<SmartIdState> {
  late final SmartIdSessionRepository _sessionRepository;
  late final SmartIdRecoveryRepository _recoveryRepository;
  late final SecureStorage _secureStorage;
  late final SmartIdProcessingRepository _processingRepository;
  late final SmartIdCompositionRepository _compositionRepository;
  late final StartSmartIdSession _startSession;
  late final AcceptSmartIdSide _acceptSide;
  late final UpdateSmartIdLayout _updateLayout;
  late final SaveSmartIdSide _saveSide;
  late final LoadSmartIdRecropPreview _loadRecropPreview;
  late final RecropSmartIdSide _recropSide;
  late final PreviewSmartIdEnhancement _previewEnhancement;
  late final EnhanceSmartIdSide _enhanceSide;
  late final ComposeSmartId _composeSmartId;
  late final PremiumAccessRepository _premiumAccess;
  SmartIdComposition? _ownedComposition;
  var _requestGeneration = 0;

  @override
  SmartIdState build() {
    _sessionRepository = ref.watch(smartIdSessionRepositoryProvider);
    _recoveryRepository = ref.watch(smartIdRecoveryRepositoryProvider);
    _secureStorage = ref.watch(secureStorageProvider);
    _processingRepository = ref.watch(smartIdProcessingRepositoryProvider);
    _compositionRepository = ref.watch(smartIdCompositionRepositoryProvider);
    final createId = ref.watch(smartIdIdFactoryProvider);
    _startSession = StartSmartIdSession(
      _sessionRepository,
      createId,
      ref.watch(smartIdClockProvider),
    );
    _acceptSide = AcceptSmartIdSide(_sessionRepository, createId);
    _updateLayout = UpdateSmartIdLayout(_sessionRepository);
    _saveSide = SaveSmartIdSide(_sessionRepository);
    _loadRecropPreview = LoadSmartIdRecropPreview(_processingRepository);
    _recropSide = RecropSmartIdSide(_processingRepository);
    _previewEnhancement = PreviewSmartIdEnhancement(_processingRepository);
    _enhanceSide = EnhanceSmartIdSide(_processingRepository);
    _composeSmartId = ComposeSmartId(
      _compositionRepository,
      const PlanSmartIdLayout(),
      createId,
    );
    _premiumAccess = ref.watch(premiumAccessRepositoryProvider);
    final active = _sessionRepository.readActive();
    ref.onDispose(() {
      _requestGeneration += 1;
      final composition = _ownedComposition;
      if (composition != null) {
        unawaited(_compositionRepository.discard(composition));
      }
    });
    if (active == null) {
      unawaited(Future<void>.microtask(_recover));
      return const SmartIdState.initial();
    }
    return SmartIdState(
      phase: active.front == null
          ? SmartIdPhase.awaitingFront
          : SmartIdPhase.reviewing,
      session: active,
      selectedSide: SmartIdSide.front,
      recropDraft: null,
      enhancementFilter: SessionEnhancementFilter.original,
      enhancementPreviewBytes: null,
      composition: null,
      failure: null,
      revision: 0,
    );
  }

  /// Starts a clean draft for [type].
  Future<void> start(SmartIdType type) async {
    if (state.isBusy) {
      return;
    }
    _requestGeneration += 1;
    final previous = state.session;
    await _discardComposition();
    if (previous != null) {
      for (final capture in previous.orderedCaptures) {
        try {
          await _processingRepository.releaseCapture(capture);
        } on SmartIdFailure {
          // A cleanup failure must not resurrect an abandoned draft.
        }
      }
    }
    final session = _startSession(type);
    state = SmartIdState(
      phase: SmartIdPhase.awaitingFront,
      session: session,
      selectedSide: SmartIdSide.front,
      recropDraft: null,
      enhancementFilter: SessionEnhancementFilter.original,
      enhancementPreviewBytes: null,
      composition: null,
      failure: null,
      revision: state.revision + 1,
    );
    await _recoveryRepository.save(session);
  }

  /// Accepts one scanner-approved side and replaces only that side.
  Future<bool> acceptPreparedSide(
    SmartIdSide side,
    PreparedPage preparedPage,
  ) async {
    final session = state.session;
    if (session == null || state.isBusy) {
      return false;
    }
    try {
      final previous = session.captureFor(side);
      var updated = _acceptSide(
        session: session,
        side: side,
        preparedPage: preparedPage,
      );
      updated = await _recoveryRepository.secureImages(updated);
      _sessionRepository.saveActive(updated);
      await _recoveryRepository.save(updated);
      await _discardComposition();
      if (previous != null) {
        try {
          await _processingRepository.releaseCapture(previous);
        } on SmartIdFailure {
          // The newly committed side remains authoritative.
        }
      }
      state = state.copyWith(
        phase: SmartIdPhase.reviewing,
        session: updated,
        selectedSide: side,
        clearRecropDraft: true,
        enhancementFilter: SessionEnhancementFilter.original,
        clearEnhancementPreview: true,
        clearComposition: true,
        clearFailure: true,
        revision: state.revision + 1,
      );
      return true;
    } on SmartIdFailure catch (failure) {
      _setFailure(failure);
      return false;
    }
  }

  /// Selects a captured side for review and editing.
  void selectSide(SmartIdSide side) {
    final session = state.session;
    if (session?.captureFor(side) == null || state.isBusy) {
      return;
    }
    state = state.copyWith(
      selectedSide: side,
      enhancementFilter: SessionEnhancementFilter.original,
      clearEnhancementPreview: true,
      clearFailure: true,
      revision: state.revision + 1,
    );
  }

  /// Changes print orientation and invalidates only the composition derivative.
  Future<void> setOrientation(SmartIdOrientation orientation) async {
    final session = state.session;
    if (session == null || state.isBusy || session.orientation == orientation) {
      return;
    }
    final updated = _updateLayout(session, orientation: orientation);
    await _discardComposition();
    state = state.copyWith(
      phase: SmartIdPhase.reviewing,
      session: updated,
      clearComposition: true,
      clearFailure: true,
      revision: state.revision + 1,
    );
    _persistLater(updated);
  }

  /// Changes the minimum A4 margin and invalidates only the composition.
  Future<void> setMargin(double marginMillimeters) async {
    final session = state.session;
    if (session == null || state.isBusy) {
      return;
    }
    try {
      final updated = _updateLayout(
        session,
        marginMillimeters: marginMillimeters,
      );
      await _discardComposition();
      state = state.copyWith(
        phase: SmartIdPhase.reviewing,
        session: updated,
        clearComposition: true,
        clearFailure: true,
        revision: state.revision + 1,
      );
      _persistLater(updated);
    } on SmartIdFailure catch (failure) {
      _setFailure(failure);
    }
  }

  /// Applies one reversible display rotation to the selected side.
  Future<void> rotateSelectedSide() async {
    final session = state.session;
    final capture = state.selectedCapture;
    if (session == null || capture == null || state.isBusy) {
      return;
    }
    final updatedCapture = capture.copyWith(page: capture.page.rotateRight());
    final updated = _saveSide(session, updatedCapture);
    await _discardComposition();
    state = state.copyWith(
      phase: SmartIdPhase.reviewing,
      session: updated,
      clearComposition: true,
      clearFailure: true,
      revision: state.revision + 1,
    );
    _persistLater(updated);
  }

  /// Loads the retained original into the shared manual crop model.
  Future<bool> beginRecrop(SmartIdSide side) async {
    final capture = state.session?.captureFor(side);
    if (capture == null || state.isBusy) {
      return false;
    }
    final generation = ++_requestGeneration;
    state = state.copyWith(
      phase: SmartIdPhase.loadingRecrop,
      selectedSide: side,
      clearFailure: true,
      revision: state.revision + 1,
    );
    try {
      final preview = await _loadRecropPreview(capture);
      if (generation != _requestGeneration) {
        return false;
      }
      final original = capture.page.originalImage;
      final crop = capture.page.cropMetadata;
      final corners = crop == null
          ? const DocumentCorners.fallback()
          : DocumentCorners(
              topLeft: NormalizedPoint(
                x: crop.corners[0].x,
                y: crop.corners[0].y,
              ),
              topRight: NormalizedPoint(
                x: crop.corners[1].x,
                y: crop.corners[1].y,
              ),
              bottomRight: NormalizedPoint(
                x: crop.corners[2].x,
                y: crop.corners[2].y,
              ),
              bottomLeft: NormalizedPoint(
                x: crop.corners[3].x,
                y: crop.corners[3].y,
              ),
            );
      final current = capture.page.processedImage ?? original;
      final draft = CropReviewDraft(
        original: CapturedPage(
          uri: original.uri,
          source: CapturedPageSource.camera,
          createdAt: state.session!.createdAt,
        ),
        analysis: DetectedDocument(
          detection: DocumentDetection(
            corners: corners,
            confidence: 1,
            observedAt: DateTime.now().toUtc(),
          ),
          imageSize: DocumentImageSize(
            width: original.width,
            height: original.height,
          ),
          previewBytes: preview,
        ),
        corners: corners,
        automaticCrop: PreparedPage(
          uri: current.uri,
          source: CapturedPageSource.camera,
          createdAt: state.session!.createdAt,
          imageSize: DocumentImageSize(
            width: current.width,
            height: current.height,
          ),
        ),
        quarterTurns: crop?.sourceQuarterTurns ?? 0,
        wasManuallyAdjusted: false,
      );
      state = state.copyWith(
        phase: SmartIdPhase.recropping,
        recropDraft: draft,
        revision: state.revision + 1,
      );
      return true;
    } on SmartIdFailure catch (failure) {
      if (generation == _requestGeneration) {
        _setFailure(failure);
      }
      return false;
    }
  }

  /// Moves one manual crop corner.
  void updateRecropCorner(DocumentCorner corner, NormalizedPoint point) {
    final draft = state.recropDraft;
    if (state.phase != SmartIdPhase.recropping || draft == null) {
      return;
    }
    state = state.copyWith(
      recropDraft: draft.updateCorner(corner, point),
      revision: state.revision + 1,
    );
  }

  /// Rotates the recrop source and corner coordinates clockwise.
  void rotateRecropClockwise() {
    final draft = state.recropDraft;
    if (state.phase != SmartIdPhase.recropping || draft == null) {
      return;
    }
    state = state.copyWith(
      recropDraft: draft.rotateClockwise(),
      revision: state.revision + 1,
    );
  }

  /// Cancels manual recrop without changing stored image stages.
  void cancelRecrop() {
    _requestGeneration += 1;
    state = state.copyWith(
      phase: SmartIdPhase.reviewing,
      clearRecropDraft: true,
      clearFailure: true,
      revision: state.revision + 1,
    );
  }

  /// Commits the recrop derivative while retaining the original.
  Future<bool> confirmRecrop() async {
    final session = state.session;
    final capture = state.selectedCapture;
    final draft = state.recropDraft;
    if (session == null ||
        capture == null ||
        draft == null ||
        !draft.canConfirm ||
        state.phase != SmartIdPhase.recropping) {
      return false;
    }
    state = state.copyWith(
      phase: SmartIdPhase.loadingRecrop,
      clearFailure: true,
      revision: state.revision + 1,
    );
    try {
      final replacement = await _recropSide(
        capture: capture,
        corners: draft.corners,
        quarterTurns: draft.quarterTurns,
      );
      var updated = _saveSide(session, replacement);
      updated = await _recoveryRepository.secureImages(updated);
      _sessionRepository.saveActive(updated);
      await _recoveryRepository.save(updated);
      await _discardComposition();
      state = state.copyWith(
        phase: SmartIdPhase.reviewing,
        session: updated,
        clearRecropDraft: true,
        clearEnhancementPreview: true,
        clearComposition: true,
        clearFailure: true,
        revision: state.revision + 1,
      );
      return true;
    } on SmartIdFailure catch (failure) {
      state = state.copyWith(
        phase: SmartIdPhase.recropping,
        failure: failure,
        revision: state.revision + 1,
      );
      return false;
    }
  }

  /// Renders one bounded filter preview for the selected side.
  Future<void> previewFilter(SessionEnhancementFilter filter) async {
    final capture = state.selectedCapture;
    if (capture == null || state.isBusy) {
      return;
    }
    final generation = ++_requestGeneration;
    state = state.copyWith(
      phase: SmartIdPhase.previewingEnhancement,
      enhancementFilter: filter,
      clearEnhancementPreview: true,
      clearFailure: true,
      revision: state.revision + 1,
    );
    try {
      final preview = await _previewEnhancement(
        capture: capture,
        filter: filter,
      );
      if (generation != _requestGeneration) {
        return;
      }
      state = state.copyWith(
        enhancementPreviewBytes: preview,
        revision: state.revision + 1,
      );
    } on SmartIdFailure catch (failure) {
      if (generation == _requestGeneration) {
        _setFailure(failure);
      }
    }
  }

  /// Applies the selected filter as a new immutable derivative.
  Future<bool> applyEnhancement() async {
    final session = state.session;
    final capture = state.selectedCapture;
    if (session == null || capture == null || state.isBusy) {
      return false;
    }
    _requestGeneration += 1;
    state = state.copyWith(
      phase: SmartIdPhase.applyingEnhancement,
      clearFailure: true,
      revision: state.revision + 1,
    );
    try {
      final replacement = await _enhanceSide(
        capture: capture,
        filter: state.enhancementFilter,
      );
      var updated = _saveSide(session, replacement);
      updated = await _recoveryRepository.secureImages(updated);
      _sessionRepository.saveActive(updated);
      await _recoveryRepository.save(updated);
      await _discardComposition();
      state = state.copyWith(
        phase: SmartIdPhase.reviewing,
        session: updated,
        clearEnhancementPreview: true,
        clearComposition: true,
        clearFailure: true,
        revision: state.revision + 1,
      );
      return true;
    } on SmartIdFailure catch (failure) {
      _setFailure(failure);
      return false;
    }
  }

  /// Clears transient filter-preview state without changing the side.
  void closeEnhancement() {
    _requestGeneration += 1;
    state = state.copyWith(
      phase: SmartIdPhase.reviewing,
      enhancementFilter: SessionEnhancementFilter.original,
      clearEnhancementPreview: true,
      clearFailure: true,
      revision: state.revision + 1,
    );
  }

  /// Builds an aligned A4 derivative on a background isolate.
  Future<bool> compose() async {
    final session = state.session;
    if (session == null || !session.canCompose || state.isBusy) {
      return false;
    }
    final access = await _premiumAccess.request(
      PremiumCapability.smartIdGeneration,
      operationId: session.sessionId,
    );
    if (!access.allowed) {
      _setFailure(
        const SmartIdFailure(
          kind: SmartIdFailureKind.trialEnded,
          code: 'smart_id_free_trial_ended',
        ),
      );
      return false;
    }
    final generation = ++_requestGeneration;
    await _discardComposition();
    state = state.copyWith(
      phase: SmartIdPhase.composing,
      clearComposition: true,
      clearFailure: true,
      revision: state.revision + 1,
    );
    try {
      final composition = await _composeSmartId(session);
      if (generation != _requestGeneration) {
        await _compositionRepository.discard(composition);
        return false;
      }
      final protected = await _secureStorage.protectFile(
        source: composition.image.uri,
        assetId:
            'smart_id/${session.sessionId}/composition/${composition.compositionId}',
      );
      final securedComposition = SmartIdComposition(
        compositionId: composition.compositionId,
        sessionId: composition.sessionId,
        image: SessionImageReference(
          uri: protected.uri,
          width: composition.image.width,
          height: composition.image.height,
        ),
        layout: composition.layout,
        createdAt: composition.createdAt,
      );
      _ownedComposition = securedComposition;
      state = state.copyWith(
        phase: SmartIdPhase.compositionReady,
        composition: securedComposition,
        revision: state.revision + 1,
      );
      return true;
    } on SmartIdFailure catch (failure) {
      if (generation == _requestGeneration) {
        _setFailure(failure);
      }
      return false;
    }
  }

  /// Clears a non-blocking failure.
  void clearFailure() {
    state = state.copyWith(
      clearFailure: true,
      phase: state.session?.front == null
          ? SmartIdPhase.awaitingFront
          : SmartIdPhase.reviewing,
      revision: state.revision + 1,
    );
  }

  Future<void> _discardComposition() async {
    final composition = _ownedComposition;
    _ownedComposition = null;
    if (composition == null) {
      return;
    }
    try {
      await _compositionRepository.discard(composition);
      final assetId = _secureStorage.assetIdFor(composition.image.uri);
      if (assetId != null) {
        await _secureStorage.deleteAsset(assetId);
      }
    } on SmartIdFailure {
      // The stale derivative is no longer referenced by workflow state.
    }
  }

  void _setFailure(SmartIdFailure failure) {
    state = state.copyWith(
      phase: SmartIdPhase.failed,
      failure: failure,
      revision: state.revision + 1,
    );
  }

  Future<void> _recover() async {
    try {
      final recovered = await _recoveryRepository.read();
      if (recovered == null || state.session != null || !ref.mounted) {
        return;
      }
      _sessionRepository.saveActive(recovered);
      state = SmartIdState(
        phase: recovered.front == null
            ? SmartIdPhase.awaitingFront
            : SmartIdPhase.reviewing,
        session: recovered,
        selectedSide: recovered.front != null
            ? SmartIdSide.front
            : SmartIdSide.back,
        recropDraft: null,
        enhancementFilter: SessionEnhancementFilter.original,
        enhancementPreviewBytes: null,
        composition: null,
        failure: null,
        revision: state.revision + 1,
      );
    } on Object {
      return;
    }
  }

  void _persistLater(SmartIdSession session) {
    unawaited(
      _recoveryRepository.save(session).onError((_, _) {
        return;
      }),
    );
  }
}
