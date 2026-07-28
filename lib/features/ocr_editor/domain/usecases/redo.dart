import 'package:patram/features/ocr_editor/domain/entities/ocr_editable_document.dart';
import 'package:patram/features/ocr_editor/domain/usecases/undo.dart';

final class Redo {
  const Redo();

  OcrHistoryResult call(
    OcrEditableDocument current,
    List<OcrEditableDocument> undo,
    List<OcrEditableDocument> redo,
  ) {
    if (redo.isEmpty) {
      return (document: current, undo: undo, redo: redo);
    }
    return (
      document: redo.last,
      undo: List.unmodifiable([...undo, current]),
      redo: List.unmodifiable(redo.take(redo.length - 1)),
    );
  }
}
