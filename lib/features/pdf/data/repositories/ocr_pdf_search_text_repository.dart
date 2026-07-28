import 'package:patram/features/ocr/domain/repositories/ocr_result_repository.dart';
import 'package:patram/features/pdf/domain/entities/pdf_export.dart';
import 'package:patram/features/pdf/domain/repositories/pdf_search_text_repository.dart';

/// Projects reviewed OCR through PDF-owned text contracts.
final class OcrPdfSearchTextRepository implements PdfSearchTextRepository {
  /// Creates the adapter from the OCR repository interface.
  const OcrPdfSearchTextRepository(this._ocrRepository);

  final OcrResultRepository _ocrRepository;

  @override
  PdfSearchText? readPageText(String sessionId, String pageId) {
    final page = _ocrRepository.read(sessionId)?.pages[pageId];
    if (page == null) {
      return null;
    }
    return PdfSearchText(
      text: page.editableText,
      hasExactLineMapping: !page.isEdited,
      lines: page.isEdited
          ? const []
          : page.lines
                .map((line) {
                  final bounds = line.boundingBox;
                  return PdfSearchTextLine(
                    text: line.text,
                    bounds: bounds == null
                        ? null
                        : PdfTextBounds(
                            left: bounds.left,
                            top: bounds.top,
                            right: bounds.right,
                            bottom: bounds.bottom,
                          ),
                  );
                })
                .toList(growable: false),
    );
  }
}
