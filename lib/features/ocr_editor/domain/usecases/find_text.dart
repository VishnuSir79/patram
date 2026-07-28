import 'package:patram/features/ocr_editor/domain/entities/ocr_editable_document.dart';

final class FindText {
  const FindText();

  List<OcrFindMatch> call(OcrEditableDocument document, String query) {
    final needle = query.trim().toLowerCase();
    if (needle.isEmpty) {
      return const [];
    }
    final results = <OcrFindMatch>[];
    for (final page in document.pages) {
      final haystack = page.text.toLowerCase();
      var offset = 0;
      while (offset <= haystack.length - needle.length) {
        final start = haystack.indexOf(needle, offset);
        if (start < 0) {
          break;
        }
        results.add(
          OcrFindMatch(
            pageId: page.pageId,
            pageIndex: page.pageIndex,
            start: start,
            end: start + needle.length,
          ),
        );
        offset = start + needle.length;
      }
    }
    return List.unmodifiable(results);
  }
}
