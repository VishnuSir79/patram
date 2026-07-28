import 'package:patram/features/ocr_editor/domain/entities/ocr_editable_document.dart';

final class UpdateText {
  const UpdateText();

  OcrEditableDocument call(
    OcrEditableDocument document,
    String pageId,
    String value,
  ) {
    final pages = document.pages
        .map((page) {
          return page.pageId == pageId ? page.copyWith(text: value) : page;
        })
        .toList(growable: false);
    if (!pages.any((page) => page.pageId == pageId)) {
      throw ArgumentError.value(pageId, 'pageId', 'Page is unavailable.');
    }
    return document.copyWith(pages: pages);
  }
}
