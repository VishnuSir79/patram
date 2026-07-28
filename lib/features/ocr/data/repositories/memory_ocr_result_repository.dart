import 'package:patram/features/ocr/domain/entities/ocr_document.dart';
import 'package:patram/features/ocr/domain/repositories/ocr_result_repository.dart';

/// Process-lifetime OCR store isolated from scan-session image storage.
final class MemoryOcrResultRepository implements OcrResultRepository {
  final Map<String, OcrDocument> _documents = {};

  @override
  void clear(String sessionId) {
    _documents.remove(sessionId);
  }

  @override
  OcrDocument? read(String sessionId) => _documents[sessionId];

  @override
  void save(OcrDocument document) {
    _documents[document.sessionId] = document;
  }
}
