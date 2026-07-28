import 'package:patram/features/ocr_editor/domain/entities/ocr_editable_document.dart';
import 'package:patram/features/ocr_editor/domain/repositories/ocr_editor_repository.dart';

final class LoadOcr {
  const LoadOcr(this._repository);

  final OcrEditorRepository _repository;

  Future<OcrEditableDocument> call(String sessionId) {
    return _repository.load(sessionId);
  }
}
