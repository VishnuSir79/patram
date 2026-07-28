import 'package:patram/features/pdf/domain/entities/pdf_export.dart';

/// System-mediated share and print boundary for generated PDF bytes.
abstract interface class PdfHandoffRepository {
  /// Opens the platform Sharesheet for [artifact].
  Future<bool> share(PdfArtifact artifact);

  /// Opens the platform print UI for [artifact].
  Future<bool> print(
    PdfArtifact artifact,
    PdfExportConfiguration configuration,
  );
}
