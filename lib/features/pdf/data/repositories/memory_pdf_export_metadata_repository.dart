import 'package:patram/features/pdf/domain/entities/pdf_export.dart';
import 'package:patram/features/pdf/domain/repositories/pdf_export_metadata_repository.dart';

/// Process-lifetime non-content export metadata store.
final class MemoryPdfExportMetadataRepository
    implements PdfExportMetadataRepository {
  final Map<String, PdfExportMetadata> _entries = {};

  @override
  void clear(String exportId) {
    _entries.remove(exportId);
  }

  @override
  PdfExportMetadata? read(String exportId) => _entries[exportId];

  @override
  List<PdfExportMetadata> readForSession(String sessionId) {
    final entries =
        _entries.values
            .where((entry) => entry.sessionId == sessionId)
            .toList(growable: false)
          ..sort((left, right) => left.createdAt.compareTo(right.createdAt));
    return List.unmodifiable(entries);
  }

  @override
  void save(PdfExportMetadata metadata) {
    _entries[metadata.exportId] = metadata;
  }
}
