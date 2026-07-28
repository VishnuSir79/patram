import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patram/features/document_session/domain/entities/scan_session.dart';
import 'package:patram/features/document_session/domain/entities/session_image.dart';
import 'package:patram/features/document_session/domain/entities/session_page.dart';
import 'package:patram/features/ocr/data/repositories/memory_ocr_result_repository.dart';
import 'package:patram/features/ocr/domain/entities/ocr_document.dart';
import 'package:patram/features/ocr/domain/entities/ocr_failure.dart';
import 'package:patram/features/ocr/domain/repositories/ocr_engine_repository.dart';
import 'package:patram/features/ocr/domain/repositories/ocr_recovery_repository.dart';
import 'package:patram/features/ocr/presentation/providers/ocr_provider.dart';
import 'package:patram/features/ocr/presentation/providers/ocr_state.dart';
import 'package:patram/features/premium/presentation/providers/premium_provider.dart';

import '../premium/premium_test_doubles.dart';

void main() {
  test('queue preserves order and retries only the failed page', () async {
    final engine = _RetryEngine(failOncePageId: 'page-2');
    final repository = MemoryOcrResultRepository();
    final requests = _RequestIds();
    final container = ProviderContainer(
      overrides: [
        ocrEngineRepositoryProvider.overrideWithValue(engine),
        ocrResultRepositoryProvider.overrideWithValue(repository),
        ocrClockProvider.overrideWithValue(() => DateTime.utc(2026, 7, 20)),
        ocrRequestIdFactoryProvider.overrideWithValue(requests.next),
      ],
    );
    addTearDown(container.dispose);
    final controller = container.read(ocrControllerProvider.notifier);

    await controller.start(_session());

    var state = container.read(ocrControllerProvider);
    expect(state.status, OcrQueueStatus.needsRetry);
    expect(state.issues.single.pageId, 'page-2');
    expect(state.document?.orderedPages.map((page) => page.pageId), [
      'page-1',
      'page-3',
    ]);
    expect(engine.attemptedPages, ['page-1', 'page-2', 'page-3']);

    await controller.retryFailedPages();

    state = container.read(ocrControllerProvider);
    expect(state.status, OcrQueueStatus.success);
    expect(state.document?.isComplete, isTrue);
    expect(state.document?.orderedPages.map((page) => page.pageId), [
      'page-1',
      'page-2',
      'page-3',
    ]);
    expect(engine.attemptedPages, ['page-1', 'page-2', 'page-3', 'page-2']);
    expect(repository.read('session-1')?.isComplete, isTrue);
    expect(engine.inputs[1].rotationDegrees, 90);
  });

  test(
    'cancellation retains completed results and queues remaining pages',
    () async {
      final engine = _CancellableEngine();
      final container = ProviderContainer(
        overrides: [
          ocrEngineRepositoryProvider.overrideWithValue(engine),
          ocrResultRepositoryProvider.overrideWithValue(
            MemoryOcrResultRepository(),
          ),
          ocrRequestIdFactoryProvider.overrideWithValue(_RequestIds().next),
        ],
      );
      addTearDown(container.dispose);
      final controller = container.read(ocrControllerProvider.notifier);

      final run = controller.start(_session());
      await engine.started.future;
      await controller.cancel();
      await run;

      final state = container.read(ocrControllerProvider);
      expect(state.status, OcrQueueStatus.cancelled);
      expect(state.document?.pages, isEmpty);
      expect(state.issues.map((issue) => issue.pageId), [
        'page-1',
        'page-2',
        'page-3',
      ]);
      expect(engine.cancelledRequestId, isNotNull);
    },
  );

  test('Free OCR rejects a session above 25 pages before processing', () async {
    final engine = _RetryEngine(failOncePageId: 'none');
    final container = ProviderContainer(
      overrides: [
        ocrEngineRepositoryProvider.overrideWithValue(engine),
        ocrResultRepositoryProvider.overrideWithValue(
          MemoryOcrResultRepository(),
        ),
        premiumAccessRepositoryProvider.overrideWithValue(
          StaticPremiumAccessRepository(premium: false),
        ),
      ],
    );
    addTearDown(container.dispose);

    await container
        .read(ocrControllerProvider.notifier)
        .start(_session(pageCount: 26));

    final state = container.read(ocrControllerProvider);
    expect(state.blockingFailure?.kind, OcrFailureKind.pageLimitReached);
    expect(engine.attemptedPages, isEmpty);
  });

  test(
    'automatically resumes only unfinished OCR pages after restart',
    () async {
      final session = _session();
      final firstPage = OcrPageText(
        pageId: 'page-1',
        pageIndex: 0,
        sourceText: 'Recovered page one',
        editableText: 'Recovered page one',
        lines: const [],
        detectedLanguages: const {'en'},
        script: OcrScript.latin,
        confidence: 0.9,
        engineVersion: 'test',
        recognizedAt: DateTime.utc(2026, 7, 25),
      );
      final document = OcrDocument(
        sessionId: session.sessionId,
        sessionCreatedAt: session.createdAt,
        pageOrder: session.pages.map((page) => page.pageId).toList(),
        pages: {'page-1': firstPage},
      );
      final snapshot = OcrRecoverySnapshot(
        state: OcrState(
          status: OcrQueueStatus.running,
          document: document,
          totalPages: 3,
          completedPages: 1,
          currentPageIndex: 1,
          currentPageId: 'page-2',
          issues: const [],
          revision: 1,
        ),
        sources: session.pages.indexed
            .map(
              (entry) => OcrRecoverySource(
                pageId: entry.$2.pageId,
                pageIndex: entry.$1,
                imageUri: entry.$2.currentPreviewImage.uri,
                rotationDegrees: entry.$2.rotationMetadata.quarterTurns * 90,
              ),
            )
            .toList(),
      );
      final engine = _RetryEngine(failOncePageId: 'never');
      final container = ProviderContainer(
        overrides: [
          ocrEngineRepositoryProvider.overrideWithValue(engine),
          ocrResultRepositoryProvider.overrideWithValue(
            MemoryOcrResultRepository(),
          ),
          ocrRecoveryRepositoryProvider.overrideWithValue(
            _RecoveryRepository(snapshot),
          ),
          ocrRequestIdFactoryProvider.overrideWithValue(_RequestIds().next),
        ],
      );
      addTearDown(container.dispose);
      container.read(ocrControllerProvider);

      for (var attempt = 0; attempt < 50; attempt += 1) {
        if (container.read(ocrControllerProvider).status ==
            OcrQueueStatus.success) {
          break;
        }
        await Future<void>.delayed(Duration.zero);
      }

      final state = container.read(ocrControllerProvider);
      expect(state.status, OcrQueueStatus.success);
      expect(state.document?.orderedPages, hasLength(3));
      expect(engine.attemptedPages, ['page-2', 'page-3']);
    },
  );
}

final class _RecoveryRepository implements OcrRecoveryRepository {
  _RecoveryRepository(this.snapshot);

  OcrRecoverySnapshot? snapshot;

  @override
  Future<void> clear() async {
    snapshot = null;
  }

  @override
  Future<OcrRecoverySnapshot?> read() async => snapshot;

  @override
  Future<void> save(OcrState state, List<OcrRecoverySource> sources) async {
    snapshot = OcrRecoverySnapshot(state: state, sources: sources);
  }
}

final class _RetryEngine implements OcrEngineRepository {
  _RetryEngine({required this.failOncePageId});

  final String failOncePageId;
  final List<String> attemptedPages = [];
  final List<OcrPageInput> inputs = [];
  var _hasFailed = false;

  @override
  Future<void> cancel(String requestId) async {}

  @override
  Future<OcrRecognition> recognizePage(OcrPageInput input) async {
    attemptedPages.add(input.pageId);
    inputs.add(input);
    if (input.pageId == failOncePageId && !_hasFailed) {
      _hasFailed = true;
      throw OcrFailure(
        kind: OcrFailureKind.recognitionFailed,
        code: 'test_recognition_failed',
        pageId: input.pageId,
      );
    }
    return OcrRecognition(
      text: 'Text for ${input.pageId}',
      lines: const [],
      detectedLanguages: const {'en'},
      script: OcrScript.latin,
      confidence: 0.9,
      engineVersion: 'test-engine',
    );
  }
}

final class _CancellableEngine implements OcrEngineRepository {
  final started = Completer<void>();
  final Map<String, Completer<OcrRecognition>> _pending = {};
  String? cancelledRequestId;

  @override
  Future<void> cancel(String requestId) async {
    cancelledRequestId = requestId;
    _pending
        .remove(requestId)
        ?.completeError(
          const OcrFailure(
            kind: OcrFailureKind.cancelled,
            code: 'ocr_cancelled',
          ),
        );
  }

  @override
  Future<OcrRecognition> recognizePage(OcrPageInput input) {
    final completer = Completer<OcrRecognition>();
    _pending[input.requestId] = completer;
    if (!started.isCompleted) {
      started.complete();
    }
    return completer.future;
  }
}

final class _RequestIds {
  var _value = 0;

  String next() {
    _value += 1;
    return 'request-$_value';
  }
}

ScanSession _session({int pageCount = 3}) {
  final pages = List.generate(
    pageCount,
    (index) => _page('page-${index + 1}', index == 1 ? 1 : 0),
  );
  return ScanSession(
    sessionId: 'session-1',
    createdAt: DateTime.utc(2026, 7, 20),
    pages: pages,
    currentPageId: 'page-1',
    scanMode: ScanMode.document,
    coverPageId: 'page-1',
    pageLimit: pageCount > ScanSession.maximumPages
        ? ScanSession.unlimitedPages
        : ScanSession.maximumPages,
  );
}

SessionPage _page(String pageId, int quarterTurns) {
  return SessionPage(
    pageId: pageId,
    originalImage: SessionImageReference(
      uri: Uri.parse('file:///$pageId-original.jpg'),
      width: 2400,
      height: 3200,
    ),
    processedImage: SessionImageReference(
      uri: Uri.parse('file:///$pageId-cropped.jpg'),
      width: 2100,
      height: 2970,
    ),
    cropMetadata: SessionCropMetadata(
      corners: const [
        SessionCropPoint(x: 0, y: 0),
        SessionCropPoint(x: 1, y: 0),
        SessionCropPoint(x: 1, y: 1),
        SessionCropPoint(x: 0, y: 1),
      ],
      sourceQuarterTurns: 0,
    ),
    enhancementMetadata: SessionEnhancementMetadata.original,
    rotationMetadata: SessionRotationMetadata(quarterTurns: quarterTurns),
  );
}
