import 'package:patram/features/ocr_editor/domain/entities/ocr_editable_document.dart';

/// Durable boundary for editable OCR deltas.
abstract interface class OcrEditorRepository {
  Future<OcrEditableDocument> load(String sessionId);

  Future<void> save(OcrEditableDocument document);
}
