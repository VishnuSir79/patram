import 'package:flutter_test/flutter_test.dart';
import 'package:patram/features/ocr/domain/entities/ocr_document.dart';

void main() {
  test('editable text never replaces source OCR or page order', () {
    final recognizedAt = DateTime.utc(2026, 7, 20);
    final first = _page('page-1', 0, 'Original one', recognizedAt);
    final second = _page('page-2', 1, 'Original two', recognizedAt);
    var document = OcrDocument(
      sessionId: 'session-1',
      sessionCreatedAt: recognizedAt,
      pageOrder: const ['page-1', 'page-2'],
      pages: const {},
    );

    document = document.withPage(second).withPage(first);
    document = document.withEditableText('page-1', 'Corrected one');

    expect(document.orderedPages.map((page) => page.pageId), [
      'page-1',
      'page-2',
    ]);
    expect(document.pages['page-1']?.sourceText, 'Original one');
    expect(document.pages['page-1']?.editableText, 'Corrected one');
    expect(document.pages['page-1']?.isEdited, isTrue);
    expect(document.pages['page-1']?.restoreSourceText().isEdited, isFalse);
    expect(document.isComplete, isTrue);
  });
}

OcrPageText _page(
  String pageId,
  int pageIndex,
  String text,
  DateTime recognizedAt,
) {
  return OcrPageText(
    pageId: pageId,
    pageIndex: pageIndex,
    sourceText: text,
    editableText: text,
    lines: const [],
    detectedLanguages: const {'en'},
    script: OcrScript.latin,
    confidence: 0.92,
    engineVersion: 'test-engine',
    recognizedAt: recognizedAt,
  );
}
