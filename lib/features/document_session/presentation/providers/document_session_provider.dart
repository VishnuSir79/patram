import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:patram/core/diagnostics/pipeline_timing.dart';
import 'package:patram/core/security/secure_storage.dart';
import 'package:patram/features/document_session/data/repositories/encrypted_scan_session_recovery_repository.dart';
import 'package:patram/features/document_session/data/repositories/memory_scan_session_repository.dart';
import 'package:patram/features/document_session/data/repositories/platform_session_image_repository.dart';
import 'package:patram/features/document_session/domain/entities/document_session_failure.dart';
import 'package:patram/features/document_session/domain/entities/scan_session.dart';
import 'package:patram/features/document_session/domain/entities/session_image.dart';
import 'package:patram/features/document_session/domain/entities/session_page.dart';
import 'package:patram/features/document_session/domain/repositories/scan_session_recovery_repository.dart';
import 'package:patram/features/document_session/domain/repositories/scan_session_repository.dart';
import 'package:patram/features/document_session/domain/repositories/session_image_repository.dart';
import 'package:patram/features/document_session/domain/usecases/clear_scan_session.dart';
import 'package:patram/features/document_session/domain/usecases/create_scan_session.dart';
import 'package:patram/features/document_session/domain/usecases/manage_session_pages.dart';
import 'package:patram/features/document_session/presentation/providers/document_session_state.dart';
import 'package:patram/features/premium/domain/entities/premium_entitlement.dart';
import 'package:patram/features/premium/domain/repositories/premium_access_repository.dart';
import 'package:patram/features/premium/presentation/providers/premium_provider.dart';

/// Active-session repository binding, replaceable in tests and future storage.
final scanSessionRepositoryProvider = Provider<ScanSessionRepository>((ref) {
  return MemoryScanSessionRepository();
});

final scanSessionRecoveryRepositoryProvider =
    Provider<ScanSessionRecoveryRepository>((ref) {
      return EncryptedScanSessionRecoveryRepository(
        ref.watch(secureStorageProvider),
      );
    });

/// Bounded native image-rendering binding, replaceable in widget tests.
final sessionImageRepositoryProvider = Provider<SessionImageRepository>((ref) {
  final repository = PlatformSessionImageRepository();
  ref.onDispose(repository.clearCache);
  return repository;
});

/// UTC clock binding.
final documentSessionClockProvider = Provider<DateTime Function()>((ref) {
  return DateTime.now;
});

/// Collision-resistant local identity binding.
final documentSessionIdFactoryProvider = Provider<String Function()>((ref) {
  final random = Random.secure();
  return () {
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    return bytes.map((value) => value.toRadixString(16).padLeft(2, '0')).join();
  };
});

/// Request key for one lazy image derivative.
final class SessionImageRequest {
  /// Creates a request.
  const SessionImageRequest({required this.image, required this.variant});

  /// Immutable source image.
  final SessionImageReference image;

  /// Required bounded representation.
  final SessionImageVariant variant;

  @override
  bool operator ==(Object other) {
    return other is SessionImageRequest &&
        other.image == image &&
        other.variant == variant;
  }

  @override
  int get hashCode => Object.hash(image, variant);
}

/// Lazily loads only previews requested by currently built widgets.
final sessionImageBytesProvider = FutureProvider.autoDispose
    .family<Uint8List, SessionImageRequest>((ref, request) {
      return ref
          .watch(sessionImageRepositoryProvider)
          .load(request.image, request.variant);
    });

/// Long-lived active session state for rotation, lifecycle, and navigation.
final documentSessionControllerProvider =
    NotifierProvider<DocumentSessionController, DocumentSessionState>(
      DocumentSessionController.new,
    );

/// Coordinates all session use cases outside widgets.
final class DocumentSessionController extends Notifier<DocumentSessionState> {
  static const _historyLimit = 50;

  final AddSessionPage _addPage = const AddSessionPage();
  final RemoveSessionPage _removePage = const RemoveSessionPage();
  final RotateSessionPageLeft _rotateLeft = const RotateSessionPageLeft();
  final RotateSessionPageRight _rotateRight = const RotateSessionPageRight();
  final ReplaceSessionPage _replacePage = const ReplaceSessionPage();
  final ReorderSessionPages _reorderPages = const ReorderSessionPages();
  final SelectSessionPage _selectPage = const SelectSessionPage();
  final SetSessionCoverPage _setCoverPage = const SetSessionCoverPage();
  final RestoreSessionPageOriginal _restoreOriginal =
      const RestoreSessionPageOriginal();
  final ApplySessionPageEnhancements _applyEnhancements =
      const ApplySessionPageEnhancements();

  final List<ScanSession?> _undoHistory = [];
  final List<ScanSession?> _redoHistory = [];
  Future<void> _persistenceTail = Future<void>.value();

  ScanSessionRepository get _repository =>
      ref.read(scanSessionRepositoryProvider);

  ScanSessionRecoveryRepository get _recoveryRepository =>
      ref.read(scanSessionRecoveryRepositoryProvider);

  PremiumAccessRepository get _premiumAccess =>
      ref.read(premiumAccessRepositoryProvider);

  String Function() get _createId => ref.read(documentSessionIdFactoryProvider);

  CreateScanSession get _createSession =>
      CreateScanSession(_createId, ref.read(documentSessionClockProvider));

  ClearScanSession get _clearSession => ClearScanSession(_repository);

  DuplicateSessionPage get _duplicatePage => DuplicateSessionPage(_createId);

  @override
  DocumentSessionState build() {
    final repository = ref.watch(scanSessionRepositoryProvider);
    ref.watch(scanSessionRecoveryRepositoryProvider);
    ref.watch(premiumAccessRepositoryProvider);
    ref.watch(documentSessionIdFactoryProvider);
    ref.watch(documentSessionClockProvider);
    final active = repository.readActive();
    if (active == null) {
      unawaited(Future<void>.microtask(_recover));
    }
    return DocumentSessionState(
      session: active,
      canUndo: false,
      canRedo: false,
      failure: null,
      revision: 0,
    );
  }

  /// Starts a new document session and resets unrelated history.
  Future<void> startSession(
    List<NewSessionPage> pages, {
    ScanMode scanMode = ScanMode.document,
    int pageLimit = ScanSession.maximumPages,
  }) async {
    try {
      final entitlement = await PipelineTiming.measure(
        'document_session.entitlement_read',
        _premiumAccess.read,
        pageCount: pages.length,
      );
      final authorizedLimit = entitlement.allows(PremiumFeature.unlimitedPages)
          ? ScanSession.unlimitedPages
          : ScanSession.maximumPages;
      if (pageLimit > authorizedLimit) {
        throw const DocumentSessionFailure(
          kind: DocumentSessionFailureKind.premiumRequired,
          code: 'premium_unlimited_pages_required',
        );
      }
      final created = PipelineTiming.measureSync(
        'document_session.page_model_creation',
        () => _createSession(
          pages: pages,
          scanMode: scanMode,
          pageLimit: pageLimit,
        ),
        pageCount: pages.length,
      );
      _undoHistory.clear();
      _redoHistory.clear();
      PipelineTiming.measureSync<void>(
        'document_session.repository_save_draft',
        () => _repository.saveActive(created),
        pageCount: pages.length,
      );
      state = DocumentSessionState(
        session: created,
        canUndo: false,
        canRedo: false,
        failure: null,
        revision: state.revision + 1,
      );
      final session = await PipelineTiming.measure(
        'document_session.secure_images',
        () => _recoveryRepository.secureImages(created),
        pageCount: pages.length,
      );
      PipelineTiming.measureSync<void>(
        'document_session.repository_save_secured',
        () => _repository.saveActive(session),
        pageCount: pages.length,
      );
      await PipelineTiming.measure<void>(
        'document_session.recovery_save',
        () => _enqueueRecovery(() => _recoveryRepository.save(session)),
        pageCount: pages.length,
      );
      state = state.copyWith(
        session: session,
        clearFailure: true,
        revision: state.revision + 1,
      );
    } on DocumentSessionFailure catch (failure) {
      _setFailure(failure);
    } on Object {
      _setFailure(
        const DocumentSessionFailure(
          kind: DocumentSessionFailureKind.imageUnavailable,
          code: 'document_session_secure_storage_failed',
        ),
      );
    }
  }

  /// Appends scanner-approved pages in capture order as one undoable action.
  Future<void> appendPages(List<NewSessionPage> inputs) async {
    final current = state.session;
    if (current == null) {
      _setFailure(
        const DocumentSessionFailure(
          kind: DocumentSessionFailureKind.missingSession,
          code: 'document_session_not_found',
        ),
      );
      return;
    }
    try {
      await _requirePremium(
        PremiumFeature.insertPages,
        code: 'premium_insert_pages_required',
      );
      var updated = current;
      if (inputs.length > current.remainingCapacity) {
        throw const DocumentSessionFailure(
          kind: DocumentSessionFailureKind.pageLimitReached,
          code: 'document_session_page_limit_reached',
        );
      }
      for (final input in inputs) {
        updated = _addPage(
          updated,
          SessionPage.fromInput(pageId: _createId(), input: input),
        );
      }
      _recordUndo(current);
      _redoHistory.clear();
      _repository.saveActive(updated);
      state = state.copyWith(
        session: updated,
        canUndo: true,
        canRedo: false,
        clearFailure: true,
        revision: state.revision + 1,
      );
      updated = await _recoveryRepository.secureImages(updated);
      _repository.saveActive(updated);
      await _enqueueRecovery(() => _recoveryRepository.save(updated));
      state = state.copyWith(session: updated, revision: state.revision + 1);
    } on DocumentSessionFailure catch (failure) {
      _setFailure(failure);
    } on Object {
      _setFailure(
        const DocumentSessionFailure(
          kind: DocumentSessionFailureKind.imageUnavailable,
          code: 'document_session_secure_storage_failed',
        ),
      );
    }
  }

  /// Selects a page without adding navigation to undo history.
  void selectPage(String pageId) {
    _mutate((session) => _selectPage(session, pageId), recordHistory: false);
  }

  /// Selects the adjacent page for keyboard navigation.
  void moveSelection(int delta) {
    final session = state.session;
    if (session == null || session.pages.isEmpty) {
      return;
    }
    final nextIndex = (session.currentPageIndex + delta).clamp(
      0,
      session.pages.length - 1,
    );
    selectPage(session.pages[nextIndex].pageId);
  }

  /// Adds a duplicate immediately after the selected page.
  Future<void> duplicateCurrentPage() async {
    if (!await _authorizePremium(
      PremiumFeature.insertPages,
      code: 'premium_insert_pages_required',
    )) {
      return;
    }
    _mutate((session) => _duplicatePage(session, _selectedId(session)));
  }

  /// Removes the selected page while preserving reversible history.
  Future<void> removeCurrentPage() async {
    if (!await _authorizePremium(
      PremiumFeature.deletePages,
      code: 'premium_delete_pages_required',
    )) {
      return;
    }
    _mutate((session) => _removePage(session, _selectedId(session)));
  }

  /// Rotates the selected page left.
  void rotateCurrentPageLeft() {
    _mutate((session) => _rotateLeft(session, _selectedId(session)));
  }

  /// Rotates the selected page right.
  void rotateCurrentPageRight() {
    _mutate((session) => _rotateRight(session, _selectedId(session)));
  }

  /// Replaces the selected page while retaining order and identity.
  Future<void> replaceCurrentPage(NewSessionPage replacement) async {
    if (!await _authorizePremium(
      PremiumFeature.replacePages,
      code: 'premium_replace_pages_required',
    )) {
      return;
    }
    _mutate(
      (session) => _replacePage(session, _selectedId(session), replacement),
    );
  }

  /// Moves a page using ReorderableListView insertion semantics.
  void reorderPages(int oldIndex, int newIndex) {
    _mutate((session) => _reorderPages(session, oldIndex, newIndex));
  }

  /// Marks the selected page as the document cover.
  void setCurrentPageAsCover() {
    _mutate((session) => _setCoverPage(session, _selectedId(session)));
  }

  /// Restores the selected page's original representation.
  void restoreCurrentPageOriginal() {
    _mutate((session) => _restoreOriginal(session, _selectedId(session)));
  }

  /// Atomically approves enhancement outputs as one undoable session action.
  Future<void> applyEnhancements(
    Map<String, SessionEnhancementMetadata> enhancements,
  ) async {
    _mutate(
      (session) => _applyEnhancements(session, enhancements),
      persist: false,
    );
    final updated = state.session;
    if (updated == null) {
      return;
    }
    try {
      final secured = await _recoveryRepository.secureImages(updated);
      _repository.saveActive(secured);
      await _enqueueRecovery(() => _recoveryRepository.save(secured));
      state = state.copyWith(
        session: secured,
        clearFailure: true,
        revision: state.revision + 1,
      );
    } on Object {
      _setFailure(
        const DocumentSessionFailure(
          kind: DocumentSessionFailureKind.imageUnavailable,
          code: 'document_session_secure_storage_failed',
        ),
      );
    }
  }

  /// Waits until every approved page mutation is durably encrypted.
  Future<ScanSession> persistCurrentSession() async {
    final session = state.session;
    if (session == null || session.pages.isEmpty) {
      throw const DocumentSessionFailure(
        kind: DocumentSessionFailureKind.missingSession,
        code: 'document_session_not_found',
      );
    }
    await _enqueueRecovery(() => _recoveryRepository.save(session));
    return state.session ?? session;
  }

  /// Clears the active page collection as an undoable action.
  void clearSession() {
    final current = state.session;
    if (current == null) {
      return;
    }
    _recordUndo(current);
    _redoHistory.clear();
    _clearSession();
    _persistUnobserved(_enqueueRecovery(_recoveryRepository.clear));
    state = state.copyWith(
      clearSession: true,
      canUndo: true,
      canRedo: false,
      clearFailure: true,
      revision: state.revision + 1,
    );
  }

  /// Restores the previous content snapshot.
  void undo() {
    if (_undoHistory.isEmpty) {
      return;
    }
    final current = state.session;
    final previous = _undoHistory.removeLast();
    _redoHistory.add(current);
    _restoreSnapshot(previous);
  }

  /// Reapplies the most recently undone content snapshot.
  void redo() {
    if (_redoHistory.isEmpty) {
      return;
    }
    final current = state.session;
    final next = _redoHistory.removeLast();
    _recordUndo(current);
    _restoreSnapshot(next);
  }

  /// Clears a non-blocking operation failure.
  void clearFailure() {
    state = state.copyWith(clearFailure: true);
  }

  void _mutate(
    ScanSession Function(ScanSession session) operation, {
    bool recordHistory = true,
    bool persist = true,
  }) {
    final current = state.session;
    if (current == null) {
      _setFailure(
        const DocumentSessionFailure(
          kind: DocumentSessionFailureKind.missingSession,
          code: 'document_session_not_found',
        ),
      );
      return;
    }
    try {
      final updated = operation(current);
      if (identical(updated, current)) {
        return;
      }
      if (recordHistory) {
        _recordUndo(current);
        _redoHistory.clear();
      }
      _repository.saveActive(updated);
      if (persist) {
        _persistLater(updated);
      }
      state = state.copyWith(
        session: updated,
        canUndo: _undoHistory.isNotEmpty,
        canRedo: _redoHistory.isNotEmpty,
        clearFailure: true,
        revision: state.revision + 1,
      );
    } on DocumentSessionFailure catch (failure) {
      _setFailure(failure);
    }
  }

  void _recordUndo(ScanSession? snapshot) {
    _undoHistory.add(snapshot);
    if (_undoHistory.length > _historyLimit) {
      _undoHistory.removeAt(0);
    }
  }

  void _restoreSnapshot(ScanSession? snapshot) {
    if (snapshot == null) {
      _repository.clearActive();
      _persistUnobserved(_enqueueRecovery(_recoveryRepository.clear));
    } else {
      _repository.saveActive(snapshot);
      _persistLater(snapshot);
    }
    state = state.copyWith(
      session: snapshot,
      clearSession: snapshot == null,
      canUndo: _undoHistory.isNotEmpty,
      canRedo: _redoHistory.isNotEmpty,
      clearFailure: true,
      revision: state.revision + 1,
    );
  }

  void _setFailure(DocumentSessionFailure failure) {
    state = state.copyWith(failure: failure, revision: state.revision + 1);
  }

  Future<void> _requirePremium(
    PremiumFeature feature, {
    required String code,
  }) async {
    final entitlement = await _premiumAccess.read();
    if (!entitlement.allows(feature)) {
      throw DocumentSessionFailure(
        kind: DocumentSessionFailureKind.premiumRequired,
        code: code,
      );
    }
  }

  Future<bool> _authorizePremium(
    PremiumFeature feature, {
    required String code,
  }) async {
    try {
      await _requirePremium(feature, code: code);
      return true;
    } on DocumentSessionFailure catch (failure) {
      _setFailure(failure);
      return false;
    }
  }

  String _selectedId(ScanSession session) {
    final selectedId = session.currentPageId;
    if (selectedId == null) {
      throw const DocumentSessionFailure(
        kind: DocumentSessionFailureKind.missingPage,
        code: 'document_session_page_not_found',
      );
    }
    return selectedId;
  }

  Future<void> _recover() async {
    try {
      final recovered = await _recoveryRepository.read();
      if (recovered == null || state.session != null || !ref.mounted) {
        return;
      }
      _repository.saveActive(recovered);
      state = state.copyWith(
        session: recovered,
        clearFailure: true,
        revision: state.revision + 1,
      );
    } on Object {
      if (ref.mounted) {
        _setFailure(
          const DocumentSessionFailure(
            kind: DocumentSessionFailureKind.missingSession,
            code: 'document_session_recovery_failed',
          ),
        );
      }
    }
  }

  void _persistLater(ScanSession session) {
    _persistUnobserved(
      _enqueueRecovery(() => _recoveryRepository.save(session)),
    );
  }

  void _persistUnobserved(Future<void> operation) {
    unawaited(
      operation.then<void>((_) {}, onError: (Object _, StackTrace _) {}),
    );
  }

  Future<void> _enqueueRecovery(Future<void> Function() operation) {
    final queued = _persistenceTail.then((_) => operation());
    _persistenceTail = queued.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return queued;
  }
}

/// Review UI state retained across navigation.
final sessionReviewUiControllerProvider =
    NotifierProvider<SessionReviewUiController, SessionReviewUiState>(
      SessionReviewUiController.new,
    );

/// Stores thumbnail viewport state outside the widget tree.
final class SessionReviewUiController extends Notifier<SessionReviewUiState> {
  @override
  SessionReviewUiState build() => const SessionReviewUiState.initial();

  /// Records the horizontal thumbnail viewport offset.
  void setThumbnailScrollOffset(double offset) {
    state = SessionReviewUiState(
      thumbnailScrollOffset: max(0, offset),
      reorderInProgress: state.reorderInProgress,
    );
  }

  /// Records whether reorder feedback should be announced.
  void setReorderInProgress(bool value) {
    state = SessionReviewUiState(
      thumbnailScrollOffset: state.thumbnailScrollOffset,
      reorderInProgress: value,
    );
  }
}
