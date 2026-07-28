/// Stable categories exposed by the OCR domain without leaking platform errors.
enum OcrFailureKind {
  /// The included free OCR sessions have already been used.
  trialEnded,

  /// Free OCR was requested for more than twenty-five approved pages.
  pageLimitReached,

  /// The requested image or page metadata was invalid.
  invalidInput,

  /// The app-private source image could not be decoded.
  imageUnavailable,

  /// The user cancelled recognition.
  cancelled,

  /// The on-device recognizer could not process the page.
  recognitionFailed,

  /// Extracted text could not be retained in the OCR result store.
  storageFailed,
}

/// A privacy-safe OCR failure suitable for state and retry decisions.
final class OcrFailure implements Exception {
  /// Creates a stable OCR failure.
  const OcrFailure({required this.kind, required this.code, this.pageId});

  /// Failure category used for recovery behavior.
  final OcrFailureKind kind;

  /// Stable diagnostic code that contains no document content or file path.
  final String code;

  /// Affected page identity, when known.
  final String? pageId;

  @override
  String toString() => 'OcrFailure(kind: $kind, code: $code)';
}
