import 'package:patram/features/pdf/domain/entities/pdf_export.dart';
import 'package:patram/features/pdf/domain/repositories/pdf_export_metadata_repository.dart';
import 'package:patram/features/pdf/domain/repositories/pdf_handoff_repository.dart';

/// Stores non-content export lifecycle metadata separately from PDF bytes.
final class SavePdfExportMetadata {
  /// Creates the use case.
  const SavePdfExportMetadata(this._repository);

  final PdfExportMetadataRepository _repository;

  /// Stores [metadata].
  void call(PdfExportMetadata metadata) => _repository.save(metadata);
}

/// Opens the platform Sharesheet for a completed artifact.
final class SharePdf {
  /// Creates the use case.
  const SharePdf(this._repository);

  final PdfHandoffRepository _repository;

  /// Returns true only when Patram's local system handoff succeeds.
  Future<bool> call(PdfArtifact artifact) => _repository.share(artifact);
}

/// Opens the platform print UI for a completed artifact.
final class PrintPdf {
  /// Creates the use case.
  const PrintPdf(this._repository);

  final PdfHandoffRepository _repository;

  /// Returns true only when the local print handoff succeeds.
  Future<bool> call(
    PdfArtifact artifact,
    PdfExportConfiguration configuration,
  ) {
    return _repository.print(artifact, configuration);
  }
}
