import 'package:flutter_test/flutter_test.dart';
import 'package:patram/features/ocr/data/repositories/memory_ocr_result_repository.dart';
import 'package:patram/features/ocr/domain/entities/ocr_document.dart';
import 'package:patram/features/pdf/data/repositories/ocr_pdf_search_text_repository.dart';

void main() {
  test('projects reviewed edits without exposing OCR repository types', () {
    final ocrRepository = MemoryOcrResultRepository();
    final recognized = OcrPageText(
      pageId: 'page-1',
      pageIndex: 0,
      sourceText: 'Raw text',
      editableText: 'Reviewed text',
      lines: const [],
      detectedLanguages: const {'en'},
      script: OcrScript.latin,
      confidence: 0.9,
      engineVersion: 'test',
      recognizedAt: DateTime.utc(2026, 7, 20),
    );
    ocrRepository.save(
      OcrDocument(
        sessionId: 'session-1',
        sessionCreatedAt: DateTime.utc(2026, 7, 20),
        pageOrder: const ['page-1'],
        pages: {'page-1': recognized},
      ),
    );

    final text = OcrPdfSearchTextRepository(
      ocrRepository,
    ).readPageText('session-1', 'page-1');

    expect(text?.text, 'Reviewed text');
    expect(text?.hasExactLineMapping, isFalse);
    expect(text?.lines, isEmpty);
  });
}
