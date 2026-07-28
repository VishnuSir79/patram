import 'package:patram/features/ocr_editor/domain/entities/ocr_editable_document.dart';

typedef OcrHistoryResult = ({
  OcrEditableDocument document,
  List<OcrEditableDocument> undo,
  List<OcrEditableDocument> redo,
});

final class Undo {
  const Undo();

  OcrHistoryResult call(
    OcrEditableDocument current,
    List<OcrEditableDocument> undo,
    List<OcrEditableDocument> redo,
  ) {
    if (undo.isEmpty) {
      return (document: current, undo: undo, redo: redo);
    }
    return (
      document: undo.last,
      undo: List.unmodifiable(undo.take(undo.length - 1)),
      redo: List.unmodifiable([...redo, current]),
    );
  }
}
