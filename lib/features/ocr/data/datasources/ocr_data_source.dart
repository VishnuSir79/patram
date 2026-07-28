/// Data-source output for one recognized text line.
final class OcrLineData {
  /// Creates a recognized line transfer object.
  const OcrLineData({
    required this.text,
    required this.left,
    required this.top,
    required this.right,
    required this.bottom,
    required this.confidence,
    required this.languageTag,
  });

  /// Recognized line text.
  final String text;

  /// Optional normalized bounding coordinates.
  final double? left;
  final double? top;
  final double? right;
  final double? bottom;

  /// Optional recognition confidence.
  final double? confidence;

  /// Optional BCP-47 language tag.
  final String? languageTag;
}

/// Data-source output selected from the available on-device script models.
final class OcrOutputData {
  /// Creates typed OCR output.
  OcrOutputData({
    required this.text,
    required this.script,
    required this.confidence,
    required this.engineVersion,
    required List<String> languages,
    required List<OcrLineData> lines,
  }) : languages = List.unmodifiable(languages),
       lines = List.unmodifiable(lines);

  /// Full page text in reading order.
  final String text;

  /// Stable native script identifier.
  final String script;

  /// Mean line confidence, when available.
  final double? confidence;

  /// Native recognizer/model version.
  final String engineVersion;

  /// Detected BCP-47 language tags.
  final List<String> languages;

  /// Recognized lines in reading order.
  final List<OcrLineData> lines;
}

/// Stable data-boundary failure with no document content or path.
final class OcrDataException implements Exception {
  /// Creates a data failure.
  const OcrDataException(this.code);

  /// Stable platform or decoding code.
  final String code;
}

/// Interface isolating the Flutter application from a concrete OCR SDK.
abstract interface class OcrDataSource {
  /// Recognizes one app-private image with its approved rotation.
  Future<OcrOutputData> recognize({
    required String requestId,
    required String path,
    required int rotationDegrees,
  });

  /// Requests cooperative cancellation for an in-flight attempt.
  Future<void> cancel(String requestId);
}
