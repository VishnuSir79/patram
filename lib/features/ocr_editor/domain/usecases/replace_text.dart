import 'package:patram/features/ocr_editor/domain/entities/ocr_editable_document.dart';
import 'package:patram/features/ocr_editor/domain/usecases/find_text.dart';
import 'package:patram/features/ocr_editor/domain/usecases/update_text.dart';

final class ReplaceText {
  const ReplaceText();

  OcrEditableDocument one(
    OcrEditableDocument document,
    OcrFindMatch match,
    String replacement,
  ) {
    final page = document.pages[match.pageIndex];
    final value = page.text.replaceRange(match.start, match.end, replacement);
    return const UpdateText()(document, page.pageId, value);
  }

  OcrEditableDocument all(
    OcrEditableDocument document,
    String query,
    String replacement,
  ) {
    final matches = const FindText()(document, query).reversed;
    var updated = document;
    for (final match in matches) {
      updated = one(updated, match, replacement);
    }
    return updated;
  }
}
