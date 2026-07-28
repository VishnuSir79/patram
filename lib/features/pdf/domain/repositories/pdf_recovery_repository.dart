import 'package:patram/features/pdf/domain/entities/pdf_export.dart';
import 'package:patram/features/pdf/presentation/providers/pdf_export_state.dart';

final class PdfRecoverySnapshot {
  PdfRecoverySnapshot({
    required this.phase,
    required this.sessionId,
    required this.configuration,
    required this.configurationLocked,
    required this.fileName,
    required List<PdfPageSource> sources,
    required this.completedPages,
    required this.metadata,
  }) : sources = List.unmodifiable(sources);

  final PdfExportPhase phase;
  final String sessionId;
  final PdfExportConfiguration configuration;
  final bool configurationLocked;
  final String fileName;
  final List<PdfPageSource> sources;
  final int completedPages;
  final PdfExportMetadata? metadata;
}

abstract interface class PdfRecoveryRepository {
  Future<PdfRecoverySnapshot?> read();

  Future<void> save({
    required PdfExportState state,
    required String fileName,
    required List<PdfPageSource> sources,
  });

  Future<void> clear();
}
