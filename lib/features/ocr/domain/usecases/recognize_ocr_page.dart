import 'package:patram/features/ocr/domain/entities/ocr_document.dart';
import 'package:patram/features/ocr/domain/repositories/ocr_engine_repository.dart';

/// Recognizes one page and attaches stable page and provenance metadata.
final class RecognizeOcrPage {
  /// Creates the use case.
  const RecognizeOcrPage(this._engine, this._clock);

  final OcrEngineRepository _engine;
  final DateTime Function() _clock;

  /// Runs on-device recognition for [input].
  Future<OcrPageText> call(OcrPageInput input) async {
    final recognition = await _engine.recognizePage(input);
    return OcrPageText(
      pageId: input.pageId,
      pageIndex: input.pageIndex,
      sourceText: recognition.text,
      editableText: recognition.text,
      lines: recognition.lines,
      detectedLanguages: recognition.detectedLanguages,
      script: recognition.script,
      confidence: recognition.confidence,
      engineVersion: recognition.engineVersion,
      recognizedAt: _clock().toUtc(),
    );
  }
}

/// Cancels one active page attempt through the engine boundary.
final class CancelOcrPage {
  /// Creates the use case.
  const CancelOcrPage(this._engine);

  final OcrEngineRepository _engine;

  /// Requests cooperative cancellation for [requestId].
  Future<void> call(String requestId) => _engine.cancel(requestId);
}
