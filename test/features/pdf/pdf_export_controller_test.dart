import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patram/core/security/secure_storage.dart';
import 'package:patram/features/document_session/domain/entities/scan_session.dart';
import 'package:patram/features/document_session/domain/entities/session_image.dart';
import 'package:patram/features/document_session/domain/entities/session_page.dart';
import 'package:patram/features/pdf/data/repositories/memory_pdf_export_metadata_repository.dart';
import 'package:patram/features/pdf/domain/entities/pdf_export.dart';
import 'package:patram/features/pdf/domain/entities/pdf_failure.dart';
import 'package:patram/features/pdf/domain/repositories/pdf_generator_repository.dart';
import 'package:patram/features/pdf/domain/repositories/pdf_handoff_repository.dart';
import 'package:patram/features/pdf/domain/repositories/pdf_recovery_repository.dart';
import 'package:patram/features/pdf/domain/repositories/pdf_search_text_repository.dart';
import 'package:patram/features/pdf/presentation/providers/pdf_export_provider.dart';
import 'package:patram/features/pdf/presentation/providers/pdf_export_state.dart';
import 'package:patram/features/premium/data/repositories/encrypted_premium_access_repository.dart';
import 'package:patram/features/premium/domain/repositories/premium_access_repository.dart';
import 'package:patram/features/premium/presentation/providers/premium_provider.dart';

import '../premium/premium_test_doubles.dart';

void main() {
  test(
    'generates in approved order and clears bytes after share handoff',
    () async {
      final generator = _FakeGenerator();
      final handoff = _FakeHandoffRepository();
      final metadata = MemoryPdfExportMetadataRepository();
      final container = _container(generator, handoff, metadata);
      addTearDown(container.dispose);
      final controller = container.read(pdfExportControllerProvider.notifier);

      controller.prepare(_session());
      expect(
        container.read(pdfExportControllerProvider).searchableAvailable,
        isTrue,
      );
      await controller.generate();

      var state = container.read(pdfExportControllerProvider);
      expect(state.phase, PdfExportPhase.ready);
      expect(generator.request?.pages.map((page) => page.pageId), [
        'page-1',
        'page-2',
      ]);
      expect(generator.request?.watermarkText, PdfWatermarks.freeBilingual);
      expect(
        generator.request?.configuration.compression,
        PdfCompressionPreset.medium,
      );
      expect(state.artifact?.byteSize, 5);
      expect(metadata.read('export-1')?.status, PdfExportStatus.completed);

      await controller.share();

      state = container.read(pdfExportControllerProvider);
      expect(state.phase, PdfExportPhase.handedOff);
      expect(state.artifact, isNull);
      expect(state.handoffKind, PdfHandoffKind.share);
      expect(handoff.shareCalls, 1);
      expect(metadata.read('export-1')?.status, PdfExportStatus.handedOff);
    },
  );

  test('verified Premium export removes the required free watermark', () async {
    final generator = _FakeGenerator();
    final verifier = TestReceiptVerifier();
    final access = EncryptedPremiumAccessRepository(
      VolatileSecureStorage(),
      receiptVerifier: verifier,
      clock: () => DateTime.utc(2026, 7, 27, 1),
    );
    final receipt = await verifier.issue(purchaseToken: 'verified-play-token');
    await access.applyVerifiedReceipt(
      purchaseToken: 'verified-play-token',
      receipt: receipt,
    );
    final container = _container(
      generator,
      _FakeHandoffRepository(),
      MemoryPdfExportMetadataRepository(),
      premiumAccess: access,
    );
    addTearDown(container.dispose);
    final controller = container.read(pdfExportControllerProvider.notifier);

    controller.prepare(_session());
    await controller.generate();

    expect(generator.request?.watermarkText, isNull);
  });

  test('verified Premium can apply a custom watermark', () async {
    final generator = _FakeGenerator();
    final verifier = TestReceiptVerifier();
    final access = EncryptedPremiumAccessRepository(
      VolatileSecureStorage(),
      receiptVerifier: verifier,
      clock: () => DateTime.utc(2026, 7, 27, 1),
    );
    await access.applyVerifiedReceipt(
      purchaseToken: 'verified-play-token',
      receipt: await verifier.issue(purchaseToken: 'verified-play-token'),
    );
    final container = _container(
      generator,
      _FakeHandoffRepository(),
      MemoryPdfExportMetadataRepository(),
      premiumAccess: access,
    );
    addTearDown(container.dispose);
    final controller = container.read(pdfExportControllerProvider.notifier);
    controller.prepare(_session());
    controller.updateConfiguration(
      PdfExportConfiguration.defaults.copyWith(
        customWatermark: 'Prepared with Patram',
      ),
    );

    await controller.generate();

    expect(generator.request?.watermarkText, 'Prepared with Patram');
  });

  test('failed generation retries with unchanged approved sources', () async {
    final generator = _FakeGenerator(failuresRemaining: 1);
    final container = _container(
      generator,
      _FakeHandoffRepository(),
      MemoryPdfExportMetadataRepository(),
    );
    addTearDown(container.dispose);
    final controller = container.read(pdfExportControllerProvider.notifier);

    controller.prepare(_session());
    await controller.generate();
    expect(
      container.read(pdfExportControllerProvider).phase,
      PdfExportPhase.failed,
    );

    await controller.retry();
    final state = container.read(pdfExportControllerProvider);
    expect(state.phase, PdfExportPhase.ready);
    expect(generator.generateCalls, 2);
  });

  test(
    'cancellation acknowledges promptly and retains source session',
    () async {
      final generator = _CancellableGenerator();
      final container = _container(
        generator,
        _FakeHandoffRepository(),
        MemoryPdfExportMetadataRepository(),
      );
      addTearDown(container.dispose);
      final controller = container.read(pdfExportControllerProvider.notifier);
      controller.prepare(_session());

      final run = controller.generate();
      await generator.started.future;
      await controller.cancel();
      await run;

      final state = container.read(pdfExportControllerProvider);
      expect(state.phase, PdfExportPhase.cancelled);
      expect(state.sessionId, 'session-1');
      expect(state.totalPages, 2);
      expect(generator.cancelledExportId, 'export-1');
    },
  );

  test('accepts a locked upstream A4 composition without reviewed text', () {
    final container = _container(
      _FakeGenerator(),
      _FakeHandoffRepository(),
      MemoryPdfExportMetadataRepository(),
    );
    addTearDown(container.dispose);
    final controller = container.read(pdfExportControllerProvider.notifier);
    final configuration = PdfExportConfiguration.defaults.copyWith(
      marginMillimeters: 0,
      compression: PdfCompressionPreset.low,
      contentMode: PdfContentMode.imageOnly,
    );

    controller.prepareApprovedSources(
      sessionId: 'smart-id-1',
      sources: [
        PdfPageSource(
          pageId: 'a4-layout',
          pageIndex: 0,
          imageUri: Uri.parse('file:///smart-id-a4.jpg'),
          pixelWidth: 2480,
          pixelHeight: 3508,
          rotationDegrees: 0,
          searchText: null,
        ),
      ],
      configuration: configuration,
      configurationLocked: true,
    );

    final state = container.read(pdfExportControllerProvider);
    expect(state.configurationLocked, isTrue);
    expect(state.searchableAvailable, isFalse);
    expect(state.totalPages, 1);
    controller.updateConfiguration(PdfExportConfiguration.defaults);
    expect(
      container.read(pdfExportControllerProvider).configuration,
      same(configuration),
    );
  });

  test('automatically restarts an interrupted export after recovery', () async {
    final sources = _session().pages.indexed
        .map(
          (entry) => PdfPageSource(
            pageId: entry.$2.pageId,
            pageIndex: entry.$1,
            imageUri: entry.$2.currentPreviewImage.uri,
            pixelWidth: entry.$2.currentPreviewImage.width,
            pixelHeight: entry.$2.currentPreviewImage.height,
            rotationDegrees: entry.$2.rotationMetadata.quarterTurns * 90,
            searchText: const _SearchTextRepository().readPageText(
              'session-1',
              entry.$2.pageId,
            ),
          ),
        )
        .toList();
    final recovery = _RecoveryRepository(
      PdfRecoverySnapshot(
        phase: PdfExportPhase.generating,
        sessionId: 'session-1',
        configuration: PdfExportConfiguration.defaults,
        configurationLocked: false,
        fileName: 'Recovered.pdf',
        sources: sources,
        completedPages: 1,
        metadata: null,
      ),
    );
    final generator = _FakeGenerator();
    final container = ProviderContainer(
      overrides: [
        pdfGeneratorRepositoryProvider.overrideWithValue(generator),
        pdfHandoffRepositoryProvider.overrideWithValue(
          _FakeHandoffRepository(),
        ),
        pdfExportMetadataRepositoryProvider.overrideWithValue(
          MemoryPdfExportMetadataRepository(),
        ),
        pdfSearchTextRepositoryProvider.overrideWithValue(
          const _SearchTextRepository(),
        ),
        pdfRecoveryRepositoryProvider.overrideWithValue(recovery),
        pdfExportIdFactoryProvider.overrideWithValue(() => 'recovered-export'),
      ],
    );
    addTearDown(container.dispose);
    container.read(pdfExportControllerProvider);

    for (var attempt = 0; attempt < 50; attempt += 1) {
      if (container.read(pdfExportControllerProvider).phase ==
          PdfExportPhase.ready) {
        break;
      }
      await Future<void>.delayed(Duration.zero);
    }

    final state = container.read(pdfExportControllerProvider);
    expect(state.phase, PdfExportPhase.ready);
    expect(state.artifact?.fileName, 'Recovered.pdf');
    expect(generator.generateCalls, 1);
    expect(generator.request?.pages.map((page) => page.pageId), [
      'page-1',
      'page-2',
    ]);
  });
}

final class _RecoveryRepository implements PdfRecoveryRepository {
  _RecoveryRepository(this.snapshot);

  PdfRecoverySnapshot? snapshot;

  @override
  Future<void> clear() async {
    snapshot = null;
  }

  @override
  Future<PdfRecoverySnapshot?> read() async => snapshot;

  @override
  Future<void> save({
    required PdfExportState state,
    required String fileName,
    required List<PdfPageSource> sources,
  }) async {
    final sessionId = state.sessionId;
    if (sessionId == null) {
      snapshot = null;
      return;
    }
    snapshot = PdfRecoverySnapshot(
      phase: state.phase,
      sessionId: sessionId,
      configuration: state.configuration,
      configurationLocked: state.configurationLocked,
      fileName: fileName,
      sources: sources,
      completedPages: state.completedPages,
      metadata: state.metadata,
    );
  }
}

ProviderContainer _container(
  PdfGeneratorRepository generator,
  PdfHandoffRepository handoff,
  MemoryPdfExportMetadataRepository metadata, {
  PremiumAccessRepository? premiumAccess,
}) {
  return ProviderContainer(
    overrides: [
      pdfGeneratorRepositoryProvider.overrideWithValue(generator),
      pdfHandoffRepositoryProvider.overrideWithValue(handoff),
      pdfExportMetadataRepositoryProvider.overrideWithValue(metadata),
      pdfSearchTextRepositoryProvider.overrideWithValue(
        const _SearchTextRepository(),
      ),
      pdfClockProvider.overrideWithValue(() => DateTime.utc(2026, 7, 20)),
      pdfExportIdFactoryProvider.overrideWithValue(() => 'export-1'),
      if (premiumAccess != null)
        premiumAccessRepositoryProvider.overrideWithValue(premiumAccess),
    ],
  );
}

final class _FakeGenerator implements PdfGeneratorRepository {
  _FakeGenerator({this.failuresRemaining = 0});

  int failuresRemaining;
  int generateCalls = 0;
  PdfExportRequest? request;

  @override
  Future<void> cancel(String exportId) async {}

  @override
  Stream<PdfGenerationEvent> generate(PdfExportRequest request) async* {
    generateCalls += 1;
    this.request = request;
    if (failuresRemaining > 0) {
      failuresRemaining -= 1;
      throw const PdfFailure(
        kind: PdfFailureKind.generationFailed,
        code: 'test_pdf_failure',
      );
    }
    yield PdfGenerationProgress(
      currentPageIndex: 0,
      completedPages: 1,
      totalPages: request.pages.length,
      progress: 0.45,
    );
    yield PdfGenerationCompleted(
      PdfArtifact(
        Uint8List.fromList([1, 2, 3, 4, 5]),
        exportId: request.exportId,
        fileName: request.fileName,
        pageCount: request.pages.length,
      ),
    );
  }
}

final class _CancellableGenerator implements PdfGeneratorRepository {
  final started = Completer<void>();
  final StreamController<PdfGenerationEvent> _events =
      StreamController<PdfGenerationEvent>();
  String? cancelledExportId;

  @override
  Future<void> cancel(String exportId) async {
    cancelledExportId = exportId;
    _events.addError(
      const PdfFailure(kind: PdfFailureKind.cancelled, code: 'pdf_cancelled'),
    );
    await _events.close();
  }

  @override
  Stream<PdfGenerationEvent> generate(PdfExportRequest request) {
    if (!started.isCompleted) {
      started.complete();
    }
    return _events.stream;
  }
}

final class _FakeHandoffRepository implements PdfHandoffRepository {
  int shareCalls = 0;

  @override
  Future<bool> print(
    PdfArtifact artifact,
    PdfExportConfiguration configuration,
  ) async {
    return true;
  }

  @override
  Future<bool> share(PdfArtifact artifact) async {
    shareCalls += 1;
    expect(artifact.isCleared, isFalse);
    return true;
  }
}

final class _SearchTextRepository implements PdfSearchTextRepository {
  const _SearchTextRepository();

  @override
  PdfSearchText readPageText(String sessionId, String pageId) {
    return PdfSearchText(
      text: 'Text for $pageId',
      hasExactLineMapping: false,
      lines: const [],
    );
  }
}

ScanSession _session() {
  return ScanSession(
    sessionId: 'session-1',
    createdAt: DateTime.utc(2026, 7, 20),
    pages: [_page('page-1', 0), _page('page-2', 1)],
    currentPageId: 'page-1',
    scanMode: ScanMode.document,
    coverPageId: 'page-1',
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
      uri: Uri.parse('file:///$pageId-approved.jpg'),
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
