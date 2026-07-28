import 'package:patram/features/pdf/domain/entities/pdf_export.dart';

/// Separate store for non-content export metadata.
abstract interface class PdfExportMetadataRepository {
  /// Returns metadata for one attempt.
  PdfExportMetadata? read(String exportId);

  /// Returns entries for one source session in creation order.
  List<PdfExportMetadata> readForSession(String sessionId);

  /// Atomically stores one metadata snapshot.
  void save(PdfExportMetadata metadata);

  /// Removes metadata without touching source documents.
  void clear(String exportId);
}
