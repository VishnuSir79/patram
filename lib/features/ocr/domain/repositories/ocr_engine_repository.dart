import 'package:patram/features/ocr/domain/entities/ocr_document.dart';

/// Interface for on-device page recognition and cooperative cancellation.
abstract interface class OcrEngineRepository {
  /// Recognizes one page without mutating its source image.
  Future<OcrRecognition> recognizePage(OcrPageInput input);

  /// Cancels the matching in-flight attempt when possible.
  Future<void> cancel(String requestId);
}
