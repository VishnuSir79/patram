import 'package:patram/features/pdf/domain/entities/pdf_export.dart';

/// Replaceable PDF composition engine boundary.
abstract interface class PdfGeneratorRepository {
  /// Generates one PDF in the background and reports page-bounded progress.
  Stream<PdfGenerationEvent> generate(PdfExportRequest request);

  /// Cancels one active attempt and clears partial in-memory output.
  Future<void> cancel(String exportId);
}
