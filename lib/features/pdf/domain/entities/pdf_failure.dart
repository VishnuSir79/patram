/// Stable failure categories for PDF generation and system handoff.
enum PdfFailureKind {
  invalidInput,
  imageUnavailable,
  textUnavailable,
  generationFailed,
  cancelled,
  shareFailed,
  printFailed,
  storageFailed,
}

/// Privacy-safe PDF failure containing no title, path, text, or image data.
final class PdfFailure implements Exception {
  /// Creates a stable PDF failure.
  const PdfFailure({required this.kind, required this.code});

  /// Failure category used for recovery behavior.
  final PdfFailureKind kind;

  /// Stable non-content diagnostic code.
  final String code;

  @override
  String toString() => 'PdfFailure(kind: $kind, code: $code)';
}
