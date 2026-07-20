/// Stable failure categories exposed by the enhancement domain.
enum ImageEnhancementFailureKind {
  invalidSource,
  sourceUnavailable,
  processingFailed,
  invalidResult,
}

/// Content-free enhancement failure safe for logs and presentation.
final class ImageEnhancementFailure implements Exception {
  /// Creates a typed failure.
  const ImageEnhancementFailure({required this.kind, required this.code});

  /// Programmatic failure category.
  final ImageEnhancementFailureKind kind;

  /// Stable diagnostic code containing no document or path information.
  final String code;

  @override
  bool operator ==(Object other) {
    return other is ImageEnhancementFailure &&
        other.kind == kind &&
        other.code == code;
  }

  @override
  int get hashCode => Object.hash(kind, code);
}
