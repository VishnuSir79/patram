import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:patram/core/diagnostics/pipeline_timing.dart';
import 'package:patram/core/security/secure_storage.dart';
import 'package:patram/features/document_session/domain/entities/scan_session.dart';
import 'package:patram/features/ocr/data/datasources/ml_kit_ocr_data_source.dart';
import 'package:patram/features/ocr/data/datasources/ocr_data_source.dart';
import 'package:patram/features/ocr/data/repositories/encrypted_ocr_recovery_repository.dart';
import 'package:patram/features/ocr/data/repositories/memory_ocr_result_repository.dart';
import 'package:patram/features/ocr/data/repositories/ml_kit_ocr_repository.dart';
import 'package:patram/features/ocr/domain/entities/ocr_document.dart';
import 'package:patram/features/ocr/domain/entities/ocr_failure.dart';
import 'package:patram/features/ocr/domain/repositories/ocr_engine_repository.dart';
import 'package:patram/features/ocr/domain/repositories/ocr_recovery_repository.dart';
import 'package:patram/features/ocr/domain/repositories/ocr_result_repository.dart';
import 'package:patram/features/ocr/domain/usecases/manage_ocr_document.dart';
import 'package:patram/features/ocr/domain/usecases/recognize_ocr_page.dart';
import 'package:patram/features/ocr/presentation/providers/ocr_state.dart';
import 'package:patram/features/premium/domain/entities/premium_entitlement.dart';
import 'package:patram/features/premium/domain/repositories/premium_access_repository.dart';
import 'package:patram/features/premium/presentation/providers/premium_provider.dart';

/// Replaceable ML Kit platform boundary.
final ocrDataSourceProvider = Provider<OcrDataSource>((ref) {
  return MlKitOcrDataSource();
});

/// Replaceable on-device OCR engine repository.
final ocrEngineRepositoryProvider = Provider<OcrEngineRepository>((ref) {
  return MlKitOcrRepository(ref.watch(ocrDataSourceProvider));
});

/// OCR result storage kept separate from scan-session image storage.
final ocrResultRepositoryProvider = Provider<OcrResultRepository>((ref) {
  return MemoryOcrResultRepository();
});

final ocrRecoveryRepositoryProvider = Provider<OcrRecoveryRepository>((ref) {
  return EncryptedOcrRecoveryRepository(ref.watch(secureStorageProvider));
});

/// UTC clock binding for recognition provenance.
final ocrClockProvider = Provider<DateTime Function()>((ref) {
  return DateTime.now;
});

/// Collision-resistant attempt identity binding.
final ocrRequestIdFactoryProvider = Provider<String Function()>((ref) {
  final random = Random.secure();
  return () {
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    return bytes.map((value) => value.toRadixString(16).padLeft(2, '0')).join();
  };
});

/// Long-lived OCR queue state that survives widget and navigation rebuilds.
final ocrControllerProvider = NotifierProvider<OcrController, OcrState>(
  OcrController.new,
);

/// Coordinates recognition, cancellation, retry, and separate result storage.
final class OcrController extends Notifier<OcrState> {
  late final OcrResultRepository _resultRepository;
  late final OcrRecoveryRepository _recoveryRepository;
  late final RecognizeOcrPage _recognizePage;
  late final CancelOcrPage _cancelPage;
  late final CreateOcrDocument _createDocument;
  late final SaveOcrPage _savePage;
  late final UpdateEditableOcrText _updateText;
  late final String Function() _createRequestId;
  late final PremiumAccessRepository _premiumAccess;

  final Map<String, _OcrPageSource> _sources = {};
  var _generation = 0;
  var _cancelRequested = false;
  String? _activeRequestId;

  @override
  OcrState build() {
    final engine = ref.watch(ocrEngineRepositoryProvider);
    _resultRepository = ref.watch(ocrResultRepositoryProvider);
    _recoveryRepository = ref.watch(ocrRecoveryRepositoryProvider);
    _recognizePage = RecognizeOcrPage(engine, ref.watch(ocrClockProvider));
    _cancelPage = CancelOcrPage(engine);
    _createDocument = CreateOcrDocument(_resultRepository);
    _savePage = SaveOcrPage(_resultRepository);
    _updateText = UpdateEditableOcrText(_resultRepository);
    _createRequestId = ref.watch(ocrRequestIdFactoryProvider);
    _premiumAccess = ref.watch(premiumAccessRepositoryProvider);
    unawaited(Future<void>.microtask(_recover));
    return OcrState.initial();
  }

  /// Starts a fresh OCR document from the approved image-stage outputs.
  Future<void> start(ScanSession session) async {
    if (state.isProcessing || session.pages.isEmpty) {
      return;
    }
    final entitlement = await PipelineTiming.measure(
      'ocr.entitlement_read',
      _premiumAccess.read,
      pageCount: session.pages.length,
    );
    if (session.pages.length > ScanSession.maximumPages &&
        !entitlement.allows(PremiumFeature.unlimitedOcr)) {
      state = OcrState.initial().copyWith(
        blockingFailure: const OcrFailure(
          kind: OcrFailureKind.pageLimitReached,
          code: 'ocr_free_page_limit_reached',
        ),
        revision: state.revision + 1,
      );
      return;
    }
    final access = await PipelineTiming.measure(
      'ocr.trial_access',
      () => _premiumAccess.request(
        PremiumCapability.ocrSession,
        operationId: session.sessionId,
      ),
      pageCount: session.pages.length,
    );
    if (!access.allowed) {
      state = OcrState.initial().copyWith(
        blockingFailure: const OcrFailure(
          kind: OcrFailureKind.trialEnded,
          code: 'ocr_free_trial_ended',
        ),
        revision: state.revision + 1,
      );
      return;
    }
    _generation += 1;
    final generation = _generation;
    _cancelRequested = false;
    _activeRequestId = null;
    final (pageOrder, document) = PipelineTiming.measureSync(
      'ocr.page_model_creation',
      () {
        _sources
          ..clear()
          ..addEntries(
            session.pages.indexed.map((entry) {
              final (index, page) = entry;
              return MapEntry(
                page.pageId,
                _OcrPageSource(
                  pageId: page.pageId,
                  pageIndex: index,
                  imageUri: page.currentPreviewImage.uri,
                  rotationDegrees: page.rotationMetadata.quarterTurns * 90,
                ),
              );
            }),
          );
        final pageOrder = session.pages
            .map((page) => page.pageId)
            .toList(growable: false);
        return (
          pageOrder,
          _createDocument(
            sessionId: session.sessionId,
            sessionCreatedAt: session.createdAt,
            pageOrder: pageOrder,
          ),
        );
      },
      pageCount: session.pages.length,
    );
    state = OcrState(
      status: OcrQueueStatus.running,
      document: document,
      totalPages: pageOrder.length,
      completedPages: 0,
      currentPageIndex: null,
      currentPageId: null,
      issues: const [],
      revision: state.revision + 1,
    );
    _persistLater();
    await PipelineTiming.measure<void>(
      'ocr.queue',
      () => _run(pageOrder, generation),
      pageCount: pageOrder.length,
    );
  }

  /// Cancels the active page and prevents later pages from starting.
  Future<void> cancel() async {
    if (!state.isProcessing ||
        _cancelRequested ||
        (state.document?.isComplete ?? false)) {
      return;
    }
    _cancelRequested = true;
    state = state.copyWith(
      status: OcrQueueStatus.cancelling,
      revision: state.revision + 1,
    );
    _persistLater();
    final requestId = _activeRequestId;
    if (requestId != null) {
      try {
        await _cancelPage(requestId);
      } on OcrFailure {
        // The queue still honours local cancellation if the native task ended.
      }
    }
  }

  /// Retries only failed, cancelled, or not-yet-processed pages.
  Future<void> retryFailedPages() async {
    if (state.isProcessing || state.issues.isEmpty) {
      return;
    }
    final pageIds =
        state.issues
            .map((issue) => issue.pageId)
            .toSet()
            .toList(growable: false)
          ..sort((left, right) {
            return _sources[left]!.pageIndex.compareTo(
              _sources[right]!.pageIndex,
            );
          });
    _generation += 1;
    final generation = _generation;
    _cancelRequested = false;
    _activeRequestId = null;
    state = state.copyWith(
      status: OcrQueueStatus.running,
      completedPages: state.totalPages - pageIds.length,
      clearCurrentPage: true,
      issues: const [],
      revision: state.revision + 1,
    );
    _persistLater();
    await _run(pageIds, generation);
  }

  /// Stores a user edit without changing source OCR text or any image stage.
  void updateEditableText(String pageId, String value) {
    final document = state.document;
    if (document == null) {
      return;
    }
    final updated = _updateText(document, pageId, value);
    state = state.copyWith(document: updated, revision: state.revision + 1);
    _persistLater();
  }

  Future<void> _run(List<String> pageIds, int generation) async {
    final issues = <OcrPageIssue>[];
    for (final pageId in pageIds) {
      if (_cancelRequested || generation != _generation) {
        break;
      }
      final source = _sources[pageId];
      final document = state.document;
      if (source == null || document == null) {
        continue;
      }
      final requestId = _createRequestId();
      _activeRequestId = requestId;
      state = state.copyWith(
        currentPageIndex: source.pageIndex,
        currentPageId: source.pageId,
        revision: state.revision + 1,
      );
      try {
        final page = await PipelineTiming.measure(
          'ocr.page_recognition',
          () => _recognizePage(
            OcrPageInput(
              requestId: requestId,
              pageId: source.pageId,
              pageIndex: source.pageIndex,
              imageUri: source.imageUri,
              rotationDegrees: source.rotationDegrees,
            ),
          ),
          pageCount: state.totalPages,
          pageIndex: source.pageIndex,
        );
        if (generation != _generation || _cancelRequested) {
          break;
        }
        final updated = PipelineTiming.measureSync(
          'ocr.page_result_save',
          () => _savePage(state.document!, page),
          pageCount: state.totalPages,
          pageIndex: source.pageIndex,
        );
        state = state.copyWith(
          document: updated,
          completedPages: state.completedPages + 1,
          revision: state.revision + 1,
        );
        _persistLater();
      } on OcrFailure catch (failure) {
        if (failure.kind == OcrFailureKind.cancelled || _cancelRequested) {
          break;
        }
        issues.add(
          OcrPageIssue(
            pageId: source.pageId,
            pageIndex: source.pageIndex,
            failure: failure,
          ),
        );
        state = state.copyWith(
          completedPages: state.completedPages + 1,
          issues: List.unmodifiable(issues),
          revision: state.revision + 1,
        );
        _persistLater();
      } finally {
        if (_activeRequestId == requestId) {
          _activeRequestId = null;
        }
      }
    }
    if (generation != _generation) {
      return;
    }
    if (_cancelRequested) {
      _finishCancelled();
      return;
    }
    state = state.copyWith(
      status: issues.isEmpty
          ? OcrQueueStatus.success
          : OcrQueueStatus.needsRetry,
      completedPages: state.totalPages,
      clearCurrentPage: true,
      issues: List.unmodifiable(issues),
      revision: state.revision + 1,
    );
    _persistLater();
  }

  void _finishCancelled() {
    final document = state.document;
    final completedIds = document?.pages.keys.toSet() ?? <String>{};
    final issues =
        _sources.values
            .where((source) => !completedIds.contains(source.pageId))
            .map(
              (source) => OcrPageIssue(
                pageId: source.pageId,
                pageIndex: source.pageIndex,
                failure: OcrFailure(
                  kind: OcrFailureKind.cancelled,
                  code: 'ocr_cancelled',
                  pageId: source.pageId,
                ),
              ),
            )
            .toList(growable: false)
          ..sort((left, right) => left.pageIndex.compareTo(right.pageIndex));
    if (issues.isEmpty && (document?.isComplete ?? false)) {
      state = state.copyWith(
        status: OcrQueueStatus.success,
        completedPages: state.totalPages,
        clearCurrentPage: true,
        issues: const [],
        revision: state.revision + 1,
      );
      _persistLater();
      return;
    }
    state = state.copyWith(
      status: OcrQueueStatus.cancelled,
      completedPages: completedIds.length,
      clearCurrentPage: true,
      issues: issues,
      revision: state.revision + 1,
    );
    _persistLater();
  }

  Future<void> _recover() async {
    try {
      final snapshot = await _recoveryRepository.read();
      if (snapshot == null || state.document != null || !ref.mounted) {
        return;
      }
      _sources
        ..clear()
        ..addEntries(
          snapshot.sources.map(
            (source) => MapEntry(
              source.pageId,
              _OcrPageSource(
                pageId: source.pageId,
                pageIndex: source.pageIndex,
                imageUri: source.imageUri,
                rotationDegrees: source.rotationDegrees,
              ),
            ),
          ),
        );
      final document = snapshot.state.document;
      if (document != null) {
        _resultRepository.save(document);
      }
      state = snapshot.state.copyWith(revision: state.revision + 1);
      if (snapshot.state.status == OcrQueueStatus.running ||
          snapshot.state.status == OcrQueueStatus.cancelling) {
        final remaining = snapshot.sources
            .where(
              (source) =>
                  !(document?.pages.containsKey(source.pageId) ?? false),
            )
            .map((source) => source.pageId)
            .toList(growable: false);
        if (remaining.isEmpty) {
          state = state.copyWith(
            status: OcrQueueStatus.success,
            completedPages: state.totalPages,
            clearCurrentPage: true,
            issues: const [],
            revision: state.revision + 1,
          );
          _persistLater();
          return;
        }
        final generation = ++_generation;
        _cancelRequested = false;
        state = state.copyWith(
          status: OcrQueueStatus.running,
          completedPages: document?.pages.length ?? 0,
          clearCurrentPage: true,
          issues: const [],
          revision: state.revision + 1,
        );
        await _run(remaining, generation);
      }
    } on Object {
      return;
    }
  }

  void _persistLater() {
    final sources = _sources.values
        .map(
          (source) => OcrRecoverySource(
            pageId: source.pageId,
            pageIndex: source.pageIndex,
            imageUri: source.imageUri,
            rotationDegrees: source.rotationDegrees,
          ),
        )
        .toList(growable: false);
    unawaited(
      _recoveryRepository.save(state, sources).onError((_, _) {
        return;
      }),
    );
  }
}

final class _OcrPageSource {
  const _OcrPageSource({
    required this.pageId,
    required this.pageIndex,
    required this.imageUri,
    required this.rotationDegrees,
  });

  final String pageId;
  final int pageIndex;
  final Uri imageUri;
  final int rotationDegrees;
}
