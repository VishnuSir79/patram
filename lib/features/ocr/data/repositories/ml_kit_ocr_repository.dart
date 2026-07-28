import 'package:patram/features/ocr/data/datasources/ocr_data_source.dart';
import 'package:patram/features/ocr/domain/entities/ocr_document.dart';
import 'package:patram/features/ocr/domain/entities/ocr_failure.dart';
import 'package:patram/features/ocr/domain/repositories/ocr_engine_repository.dart';

/// Maps the ML Kit data boundary into stable OCR domain contracts.
final class MlKitOcrRepository implements OcrEngineRepository {
  /// Creates the repository.
  const MlKitOcrRepository(this._dataSource);

  final OcrDataSource _dataSource;

  @override
  Future<void> cancel(String requestId) async {
    try {
      await _dataSource.cancel(requestId);
    } on OcrDataException catch (error) {
      if (error.code != 'ocr_request_not_found') {
        throw _mapFailure(error, null);
      }
    }
  }

  @override
  Future<OcrRecognition> recognizePage(OcrPageInput input) async {
    if (input.imageUri.scheme != 'file') {
      throw OcrFailure(
        kind: OcrFailureKind.invalidInput,
        code: 'ocr_image_uri_unsupported',
        pageId: input.pageId,
      );
    }
    try {
      final output = await _dataSource.recognize(
        requestId: input.requestId,
        path: input.imageUri.toFilePath(),
        rotationDegrees: input.rotationDegrees,
      );
      final script = switch (output.script) {
        'latin' => OcrScript.latin,
        'devanagari' => OcrScript.devanagari,
        _ => throw const OcrDataException('ocr_script_unsupported'),
      };
      return OcrRecognition(
        text: output.text,
        lines: output.lines.map(_mapLine).toList(growable: false),
        detectedLanguages: output.languages.toSet(),
        script: script,
        confidence: output.confidence,
        engineVersion: output.engineVersion,
      );
    } on OcrDataException catch (error) {
      throw _mapFailure(error, input.pageId);
    } on UnsupportedError {
      throw OcrFailure(
        kind: OcrFailureKind.invalidInput,
        code: 'ocr_image_uri_unsupported',
        pageId: input.pageId,
      );
    }
  }

  OcrTextLine _mapLine(OcrLineData line) {
    final hasBounds =
        line.left != null &&
        line.top != null &&
        line.right != null &&
        line.bottom != null;
    return OcrTextLine(
      text: line.text,
      boundingBox: hasBounds
          ? OcrBoundingBox(
              left: line.left!.clamp(0, 1),
              top: line.top!.clamp(0, 1),
              right: line.right!.clamp(0, 1),
              bottom: line.bottom!.clamp(0, 1),
            )
          : null,
      confidence: line.confidence,
      languageTag: line.languageTag,
    );
  }

  OcrFailure _mapFailure(OcrDataException error, String? pageId) {
    final kind = switch (error.code) {
      'ocr_cancelled' => OcrFailureKind.cancelled,
      'ocr_image_unavailable' => OcrFailureKind.imageUnavailable,
      'ocr_invalid_arguments' ||
      'ocr_invalid_response' ||
      'ocr_script_unsupported' => OcrFailureKind.invalidInput,
      _ => OcrFailureKind.recognitionFailed,
    };
    return OcrFailure(kind: kind, code: error.code, pageId: pageId);
  }
}
