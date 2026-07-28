import 'package:patram/features/pdf/domain/entities/pdf_export.dart';
import 'package:patram/features/pdf/domain/entities/pdf_failure.dart';
import 'package:patram/features/pdf/domain/repositories/pdf_generator_repository.dart';

/// Validates and starts one background PDF generation attempt.
final class GeneratePdf {
  /// Creates the use case.
  const GeneratePdf(this._repository);

  final PdfGeneratorRepository _repository;

  /// Emits progress followed by exactly one completed artifact.
  Stream<PdfGenerationEvent> call(PdfExportRequest request) {
    if (request.pages.any((page) => page.imageUri.scheme != 'file')) {
      throw const PdfFailure(
        kind: PdfFailureKind.invalidInput,
        code: 'pdf_image_uri_unsupported',
      );
    }
    if (request.configuration.contentMode == PdfContentMode.searchable &&
        request.pages.any((page) => page.searchText == null)) {
      throw const PdfFailure(
        kind: PdfFailureKind.textUnavailable,
        code: 'pdf_reviewed_text_unavailable',
      );
    }
    return _repository.generate(request);
  }
}

/// Cancels one active background generation attempt.
final class CancelPdfExport {
  /// Creates the use case.
  const CancelPdfExport(this._repository);

  final PdfGeneratorRepository _repository;

  /// Cancels [exportId].
  Future<void> call(String exportId) => _repository.cancel(exportId);
}
