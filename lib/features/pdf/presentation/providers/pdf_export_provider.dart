import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:patram/core/diagnostics/pipeline_timing.dart';
import 'package:patram/core/security/secure_storage.dart';
import 'package:patram/features/document_session/domain/entities/scan_session.dart';
import 'package:patram/features/ocr/presentation/providers/ocr_provider.dart';
import 'package:patram/features/pdf/data/datasources/isolate_pdf_data_source.dart';
import 'package:patram/features/pdf/data/datasources/pdf_data_source.dart';
import 'package:patram/features/pdf/data/datasources/printing_pdf_handoff_data_source.dart';
import 'package:patram/features/pdf/data/repositories/encrypted_pdf_recovery_repository.dart';
import 'package:patram/features/pdf/data/repositories/memory_pdf_export_metadata_repository.dart';
import 'package:patram/features/pdf/data/repositories/ocr_pdf_search_text_repository.dart';
import 'package:patram/features/pdf/data/repositories/pdf_generator_repository_impl.dart';
import 'package:patram/features/pdf/data/repositories/printing_pdf_handoff_repository.dart';
import 'package:patram/features/pdf/domain/entities/pdf_export.dart';
import 'package:patram/features/pdf/domain/entities/pdf_failure.dart';
import 'package:patram/features/pdf/domain/repositories/pdf_export_metadata_repository.dart';
import 'package:patram/features/pdf/domain/repositories/pdf_generator_repository.dart';
import 'package:patram/features/pdf/domain/repositories/pdf_handoff_repository.dart';
import 'package:patram/features/pdf/domain/repositories/pdf_recovery_repository.dart';
import 'package:patram/features/pdf/domain/repositories/pdf_search_text_repository.dart';
import 'package:patram/features/pdf/domain/usecases/generate_pdf.dart';
import 'package:patram/features/pdf/domain/usecases/manage_pdf_export.dart';
import 'package:patram/features/pdf/presentation/providers/pdf_export_state.dart';
import 'package:patram/features/premium/domain/entities/premium_entitlement.dart';
import 'package:patram/features/premium/presentation/providers/premium_provider.dart';

/// Replaceable background PDF worker boundary.
final pdfDataSourceProvider = Provider<PdfDataSource>((ref) {
  return IsolatePdfDataSource();
});

/// Replaceable PDF generator repository.
final pdfGeneratorRepositoryProvider = Provider<PdfGeneratorRepository>((ref) {
  return PdfGeneratorRepositoryImpl(ref.watch(pdfDataSourceProvider));
});

/// Replaceable Flutter printing plugin boundary.
final pdfHandoffDataSourceProvider = Provider<PdfHandoffDataSource>((ref) {
  return PrintingPdfHandoffDataSource();
});

/// System share and print repository.
final pdfHandoffRepositoryProvider = Provider<PdfHandoffRepository>((ref) {
  return PrintingPdfHandoffRepository(ref.watch(pdfHandoffDataSourceProvider));
});

/// Separate non-content export metadata storage.
final pdfExportMetadataRepositoryProvider =
    Provider<PdfExportMetadataRepository>((ref) {
      return MemoryPdfExportMetadataRepository();
    });

final pdfRecoveryRepositoryProvider = Provider<PdfRecoveryRepository>((ref) {
  return EncryptedPdfRecoveryRepository(ref.watch(secureStorageProvider));
});

/// OCR-to-PDF adapter depending only on repository/domain interfaces.
final pdfSearchTextRepositoryProvider = Provider<PdfSearchTextRepository>((
  ref,
) {
  return OcrPdfSearchTextRepository(ref.watch(ocrResultRepositoryProvider));
});

/// UTC export clock binding.
final pdfClockProvider = Provider<DateTime Function()>((ref) {
  return DateTime.now;
});

/// Collision-resistant export attempt identity binding.
final pdfExportIdFactoryProvider = Provider<String Function()>((ref) {
  final random = Random.secure();
  return () {
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    return bytes.map((value) => value.toRadixString(16).padLeft(2, '0')).join();
  };
});

/// Long-lived PDF export workflow state.
final pdfExportControllerProvider =
    NotifierProvider<PdfExportController, PdfExportState>(
      PdfExportController.new,
    );

/// Coordinates configuration, generation, cancellation, retry, and handoff.
final class PdfExportController extends Notifier<PdfExportState> {
  late final GeneratePdf _generatePdf;
  late final CancelPdfExport _cancelExport;
  late final SharePdf _sharePdf;
  late final PrintPdf _printPdf;
  late final SavePdfExportMetadata _saveMetadata;
  late final PdfSearchTextRepository _textRepository;
  late final PdfRecoveryRepository _recoveryRepository;
  late final DateTime Function() _clock;
  late final String Function() _createExportId;

  List<PdfPageSource> _sources = const [];
  StreamSubscription<PdfGenerationEvent>? _subscription;
  PdfExportRequest? _activeRequest;
  PdfArtifact? _artifact;
  String _fileName = 'Patram-Document.pdf';

  @override
  PdfExportState build() {
    final generator = ref.read(pdfGeneratorRepositoryProvider);
    final handoff = ref.read(pdfHandoffRepositoryProvider);
    _generatePdf = GeneratePdf(generator);
    _cancelExport = CancelPdfExport(generator);
    _sharePdf = SharePdf(handoff);
    _printPdf = PrintPdf(handoff);
    _saveMetadata = SavePdfExportMetadata(
      ref.read(pdfExportMetadataRepositoryProvider),
    );
    _textRepository = ref.read(pdfSearchTextRepositoryProvider);
    _recoveryRepository = ref.read(pdfRecoveryRepositoryProvider);
    _clock = ref.read(pdfClockProvider);
    _createExportId = ref.read(pdfExportIdFactoryProvider);
    ref.onDispose(() {
      _artifact?.clear();
      _artifact = null;
      final subscription = _subscription;
      if (subscription != null) {
        unawaited(subscription.cancel());
      }
      final request = _activeRequest;
      if (request != null) {
        unawaited(_cancelExport(request.exportId));
      }
    });
    unawaited(Future<void>.microtask(_recover));
    return const PdfExportState.initial();
  }

  /// Prepares configuration from approved page-stage outputs only.
  void prepare(ScanSession session) {
    if (state.isBusy || session.pages.isEmpty) {
      return;
    }
    final sources = PipelineTiming.measureSync(
      'pdf.source_model_creation',
      () => session.pages.indexed
          .map((entry) {
            final (index, page) = entry;
            final image = page.currentPreviewImage;
            return PdfPageSource(
              pageId: page.pageId,
              pageIndex: index,
              imageUri: image.uri,
              pixelWidth: image.width,
              pixelHeight: image.height,
              rotationDegrees: page.rotationMetadata.quarterTurns * 90,
              searchText: _textRepository.readPageText(
                session.sessionId,
                page.pageId,
              ),
            );
          })
          .toList(growable: false),
      pageCount: session.pages.length,
    );
    final searchableAvailable = sources.every(
      (page) => page.searchText != null,
    );
    final configuration = PdfExportConfiguration.defaults.copyWith(
      contentMode: searchableAvailable
          ? PdfContentMode.searchable
          : PdfContentMode.imageOnly,
    );
    prepareApprovedSources(
      sessionId: session.sessionId,
      sources: sources,
      configuration: configuration,
    );
  }

  /// Prepares already-approved sources from an upstream composition workflow.
  void prepareApprovedSources({
    required String sessionId,
    required List<PdfPageSource> sources,
    required PdfExportConfiguration configuration,
    String fileName = 'Patram-Document.pdf',
    bool configurationLocked = false,
  }) {
    if (state.isBusy ||
        sources.isEmpty ||
        sources.indexed.any((entry) => entry.$1 != entry.$2.pageIndex) ||
        sources.any((source) => source.imageUri.scheme != 'file') ||
        (configuration.contentMode == PdfContentMode.searchable &&
            sources.any((source) => source.searchText == null))) {
      return;
    }
    _artifact?.clear();
    _artifact = null;
    _sources = List.unmodifiable(sources);
    _fileName = fileName;
    final searchableAvailable = sources.every(
      (page) => page.searchText != null,
    );
    _activeRequest = null;
    state = PdfExportState(
      phase: PdfExportPhase.configuring,
      sessionId: sessionId,
      configuration: configuration,
      configurationLocked: configurationLocked,
      searchableAvailable: searchableAvailable,
      totalPages: _sources.length,
      completedPages: 0,
      currentPageIndex: null,
      progress: 0,
      artifact: null,
      metadata: null,
      failure: null,
      handoffKind: null,
      revision: state.revision + 1,
    );
    _persistLater();
  }

  /// Updates settings before generation.
  void updateConfiguration(PdfExportConfiguration configuration) {
    if (state.phase != PdfExportPhase.configuring ||
        state.configurationLocked) {
      return;
    }
    if (configuration.contentMode == PdfContentMode.searchable &&
        !state.searchableAvailable) {
      return;
    }
    state = state.copyWith(
      configuration: configuration,
      revision: state.revision + 1,
    );
    _persistLater();
  }

  /// Generates a PDF with the current settings.
  Future<void> generate() async {
    if (state.isBusy || _sources.isEmpty || state.sessionId == null) {
      return;
    }
    _artifact?.clear();
    _artifact = null;
    await _subscription?.cancel();
    final entitlement = await PipelineTiming.measure(
      'pdf.entitlement_read',
      ref.read(premiumAccessRepositoryProvider).read,
      pageCount: _sources.length,
    );
    if (!ref.mounted) {
      return;
    }
    final premiumCompression = entitlement.allows(
      PremiumFeature.pdfCompression,
    );
    final effectiveConfiguration = premiumCompression
        ? state.configuration
        : state.configuration.copyWith(
            compression: PdfCompressionPreset.medium,
          );
    final requestedWatermark = effectiveConfiguration.customWatermark?.trim();
    final watermarkText = entitlement.allows(PremiumFeature.watermarkRemoval)
        ? requestedWatermark == null || requestedWatermark.isEmpty
              ? null
              : requestedWatermark
        : PdfWatermarks.freeBilingual;
    final now = _clock().toUtc();
    final request = PipelineTiming.measureSync(
      'pdf.export_model_creation',
      () => PdfExportRequest(
        exportId: _createExportId(),
        sessionId: state.sessionId!,
        fileName: _fileName,
        configuration: effectiveConfiguration,
        pages: _sources,
        watermarkText: watermarkText,
      ),
      pageCount: _sources.length,
    );
    _activeRequest = request;
    final metadata = PdfExportMetadata(
      exportId: request.exportId,
      sessionId: request.sessionId,
      createdAt: now,
      updatedAt: now,
      status: PdfExportStatus.generating,
      configuration: request.configuration,
      pageCount: request.pages.length,
      byteSize: null,
      failureCode: null,
      handoffKind: null,
    );
    _saveMetadata(metadata);
    state = state.copyWith(
      phase: PdfExportPhase.generating,
      completedPages: 0,
      clearCurrentPage: true,
      progress: 0,
      clearArtifact: true,
      metadata: metadata,
      clearFailure: true,
      clearHandoff: true,
      revision: state.revision + 1,
    );
    _persistLater();
    await PipelineTiming.measure<void>('pdf.generation', () async {
      final completion = Completer<void>();
      var completedArtifact = false;
      try {
        final stream = _generatePdf(request);
        _subscription = stream.listen(
          (event) {
            switch (event) {
              case PdfGenerationProgress():
                _onProgress(event);
              case PdfGenerationCompleted():
                completedArtifact = true;
                _onCompleted(event.artifact);
            }
          },
          onError: (Object error, StackTrace stackTrace) {
            _onFailure(error);
            if (!completion.isCompleted) {
              completion.complete();
            }
          },
          onDone: () {
            if (!completedArtifact &&
                state.phase == PdfExportPhase.generating) {
              _onFailure(
                const PdfFailure(
                  kind: PdfFailureKind.generationFailed,
                  code: 'pdf_generation_incomplete',
                ),
              );
            }
            if (!completion.isCompleted) {
              completion.complete();
            }
          },
          cancelOnError: false,
        );
      } on Object catch (error) {
        _onFailure(error);
        if (!completion.isCompleted) {
          completion.complete();
        }
      }
      await completion.future;
    }, pageCount: request.pages.length);
  }

  /// Cancels generation while preserving the approved session and OCR.
  Future<void> cancel() async {
    final request = _activeRequest;
    if (request == null || state.phase != PdfExportPhase.generating) {
      return;
    }
    state = state.copyWith(
      phase: PdfExportPhase.cancelling,
      revision: state.revision + 1,
    );
    _persistLater();
    try {
      await _cancelExport(request.exportId);
    } on PdfFailure {
      // Local state still honours cancellation if the worker already exited.
    }
    if (state.phase == PdfExportPhase.cancelling) {
      _setCancelled();
    }
  }

  /// Retries generation with the same approved sources and settings.
  Future<void> retry() => generate();

  /// Opens Android's Sharesheet and clears PDF bytes after local handoff.
  Future<void> share() => _handoff(PdfHandoffKind.share);

  /// Opens Android's print UI and clears PDF bytes after local handoff.
  Future<void> print() => _handoff(PdfHandoffKind.print);

  /// Clears generated PDF content without touching source images or text.
  void discardArtifact() {
    _artifact?.clear();
    _artifact = null;
    _activeRequest = null;
    state = state.copyWith(
      phase: PdfExportPhase.configuring,
      completedPages: 0,
      clearCurrentPage: true,
      progress: 0,
      clearArtifact: true,
      clearFailure: true,
      clearHandoff: true,
      revision: state.revision + 1,
    );
    unawaited(_recoveryRepository.clear());
  }

  void _onProgress(PdfGenerationProgress event) {
    if (state.phase != PdfExportPhase.generating) {
      return;
    }
    state = state.copyWith(
      completedPages: event.completedPages,
      currentPageIndex: event.currentPageIndex,
      progress: event.progress,
      revision: state.revision + 1,
    );
    _persistLater();
  }

  void _onCompleted(PdfArtifact artifact) {
    if (state.phase != PdfExportPhase.generating) {
      artifact.clear();
      return;
    }
    final metadata = state.metadata?.copyWith(
      updatedAt: _clock().toUtc(),
      status: PdfExportStatus.completed,
      byteSize: artifact.byteSize,
      clearFailure: true,
    );
    if (metadata != null) {
      _saveMetadata(metadata);
    }
    _artifact = artifact;
    _activeRequest = null;
    state = state.copyWith(
      phase: PdfExportPhase.ready,
      completedPages: state.totalPages,
      clearCurrentPage: true,
      progress: 1,
      artifact: artifact,
      metadata: metadata,
      clearFailure: true,
      revision: state.revision + 1,
    );
    _persistLater();
  }

  void _onFailure(Object error) {
    final failure = error is PdfFailure
        ? error
        : const PdfFailure(
            kind: PdfFailureKind.generationFailed,
            code: 'pdf_generation_failed',
          );
    if (failure.kind == PdfFailureKind.cancelled ||
        state.phase == PdfExportPhase.cancelling) {
      _setCancelled();
      return;
    }
    final metadata = state.metadata?.copyWith(
      updatedAt: _clock().toUtc(),
      status: PdfExportStatus.failed,
      failureCode: failure.code,
    );
    if (metadata != null) {
      _saveMetadata(metadata);
    }
    _activeRequest = null;
    state = state.copyWith(
      phase: PdfExportPhase.failed,
      clearCurrentPage: true,
      metadata: metadata,
      failure: failure,
      revision: state.revision + 1,
    );
    _persistLater();
  }

  void _setCancelled() {
    final metadata = state.metadata?.copyWith(
      updatedAt: _clock().toUtc(),
      status: PdfExportStatus.cancelled,
      failureCode: 'pdf_cancelled',
    );
    if (metadata != null) {
      _saveMetadata(metadata);
    }
    _activeRequest = null;
    state = state.copyWith(
      phase: PdfExportPhase.cancelled,
      clearCurrentPage: true,
      metadata: metadata,
      failure: const PdfFailure(
        kind: PdfFailureKind.cancelled,
        code: 'pdf_cancelled',
      ),
      revision: state.revision + 1,
    );
    _persistLater();
  }

  Future<void> _handoff(PdfHandoffKind kind) async {
    final artifact = state.artifact;
    if (artifact == null || state.phase != PdfExportPhase.ready) {
      return;
    }
    state = state.copyWith(
      phase: PdfExportPhase.handingOff,
      clearFailure: true,
      revision: state.revision + 1,
    );
    try {
      final handedOff = switch (kind) {
        PdfHandoffKind.share => await _sharePdf(artifact),
        PdfHandoffKind.print => await _printPdf(artifact, state.configuration),
      };
      if (!handedOff) {
        state = state.copyWith(
          phase: PdfExportPhase.ready,
          revision: state.revision + 1,
        );
        return;
      }
      final metadata = state.metadata?.copyWith(
        updatedAt: _clock().toUtc(),
        status: PdfExportStatus.handedOff,
        handoffKind: kind,
      );
      if (metadata != null) {
        _saveMetadata(metadata);
      }
      artifact.clear();
      _artifact = null;
      state = state.copyWith(
        phase: PdfExportPhase.handedOff,
        clearArtifact: true,
        metadata: metadata,
        handoffKind: kind,
        revision: state.revision + 1,
      );
      _persistLater();
    } on PdfFailure catch (failure) {
      state = state.copyWith(
        phase: PdfExportPhase.ready,
        failure: failure,
        revision: state.revision + 1,
      );
      _persistLater();
    }
  }

  Future<void> _recover() async {
    try {
      final snapshot = await _recoveryRepository.read();
      if (snapshot == null || state.sessionId != null || !ref.mounted) {
        return;
      }
      prepareApprovedSources(
        sessionId: snapshot.sessionId,
        sources: snapshot.sources,
        configuration: snapshot.configuration,
        fileName: snapshot.fileName,
        configurationLocked: snapshot.configurationLocked,
      );
      state = state.copyWith(
        completedPages: snapshot.completedPages.clamp(
          0,
          snapshot.sources.length,
        ),
        metadata: snapshot.metadata,
        revision: state.revision + 1,
      );
      if (snapshot.metadata != null) {
        _saveMetadata(snapshot.metadata!);
      }
      if (snapshot.phase == PdfExportPhase.generating ||
          snapshot.phase == PdfExportPhase.cancelling ||
          snapshot.phase == PdfExportPhase.ready) {
        await generate();
      } else if (snapshot.phase == PdfExportPhase.failed) {
        state = state.copyWith(
          phase: PdfExportPhase.failed,
          failure: const PdfFailure(
            kind: PdfFailureKind.generationFailed,
            code: 'pdf_recovered_failed_export',
          ),
          revision: state.revision + 1,
        );
      } else if (snapshot.phase == PdfExportPhase.cancelled) {
        state = state.copyWith(
          phase: PdfExportPhase.cancelled,
          failure: const PdfFailure(
            kind: PdfFailureKind.cancelled,
            code: 'pdf_cancelled',
          ),
          revision: state.revision + 1,
        );
      }
    } on Object {
      return;
    }
  }

  void _persistLater() {
    unawaited(
      _recoveryRepository
          .save(state: state, fileName: _fileName, sources: _sources)
          .onError((_, _) {
            return;
          }),
    );
  }
}
