import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patram/features/document_session/domain/entities/session_image.dart';
import 'package:patram/features/ocr/domain/entities/ocr_document.dart';
import 'package:patram/features/ocr_editor/domain/entities/ocr_editable_document.dart';
import 'package:patram/features/ocr_editor/domain/repositories/ocr_editor_repository.dart';
import 'package:patram/features/ocr_editor/presentation/providers/ocr_editor_provider.dart';
import 'package:patram/features/ocr_editor/presentation/providers/ocr_editor_state.dart';

void main() {
  test(
    'edits, finds, replaces, undoes, redoes, and saves without rerunning OCR',
    () async {
      final repository = _MemoryOcrEditorRepository(_document());
      final container = ProviderContainer(
        overrides: [ocrEditorRepositoryProvider.overrideWithValue(repository)],
      );
      addTearDown(container.dispose);
      final controller = container.read(ocrEditorControllerProvider.notifier);

      await controller.open('session-1');
      expect(
        container.read(ocrEditorControllerProvider).status,
        OcrEditorStatus.ready,
      );

      controller.updatePageText('Invoice total 200');
      controller.find('total');
      expect(container.read(ocrEditorControllerProvider).matches, hasLength(1));

      controller.replaceCurrent('amount');
      expect(
        container.read(ocrEditorControllerProvider).currentPage?.text,
        'Invoice amount 200',
      );

      controller.undo();
      expect(
        container.read(ocrEditorControllerProvider).currentPage?.text,
        'Invoice total 200',
      );
      controller.redo();
      expect(
        container.read(ocrEditorControllerProvider).currentPage?.text,
        'Invoice amount 200',
      );

      await controller.saveNow();
      expect(repository.saved?.pages.single.text, 'Invoice amount 200');
      expect(repository.loadCount, 1);
    },
  );
}

OcrEditableDocument _document() {
  return OcrEditableDocument(
    sessionId: 'session-1',
    createdAt: DateTime.utc(2026, 7, 20),
    title: 'Invoice',
    pages: [
      OcrEditablePage(
        pageId: 'page-1',
        pageIndex: 0,
        image: SessionImageReference(
          uri: Uri.file('page.jpg'),
          width: 100,
          height: 140,
        ),
        rotationQuarterTurns: 0,
        sourceText: 'Invoice total 100',
        text: 'Invoice total 100',
        lines: const [
          OcrTextLine(
            text: 'Invoice total 100',
            boundingBox: OcrBoundingBox(
              left: 0.1,
              top: 0.1,
              right: 0.9,
              bottom: 0.2,
            ),
            confidence: 0.92,
          ),
        ],
      ),
    ],
  );
}

final class _MemoryOcrEditorRepository implements OcrEditorRepository {
  _MemoryOcrEditorRepository(this.document);

  final OcrEditableDocument document;
  OcrEditableDocument? saved;
  var loadCount = 0;

  @override
  Future<OcrEditableDocument> load(String sessionId) async {
    loadCount += 1;
    return document;
  }

  @override
  Future<void> save(OcrEditableDocument document) async => saved = document;
}
