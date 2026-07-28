/// Stable Smart ID failure categories safe for presentation mapping.
enum SmartIdFailureKind {
  trialEnded,
  invalidInput,
  missingFront,
  unsupportedBack,
  imageUnavailable,
  cropFailed,
  enhancementFailed,
  compositionFailed,
  storageFailed,
}

/// Privacy-safe failure crossing Smart ID domain boundaries.
final class SmartIdFailure implements Exception {
  /// Creates a failure with a stable non-content code.
  const SmartIdFailure({required this.kind, required this.code});

  /// Coarse recovery category.
  final SmartIdFailureKind kind;

  /// Stable log-safe code containing no paths or document data.
  final String code;
}
