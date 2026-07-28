import 'package:patram/features/ocr/domain/entities/ocr_document.dart';

/// Independent store for OCR output and editable text.
abstract interface class OcrResultRepository {
  /// Returns retained OCR for [sessionId], when present.
  OcrDocument? read(String sessionId);

  /// Atomically replaces retained OCR for its source session.
  void save(OcrDocument document);

  /// Removes OCR output without touching source images.
  void clear(String sessionId);
}
