/// Stable failure categories exposed by the document-session domain.
enum DocumentSessionFailureKind {
  missingSession,
  missingPage,
  pageLimitReached,
  premiumRequired,
  invalidReorder,
  imageUnavailable,
}

/// Content-free failure safe to surface through presentation state.
final class DocumentSessionFailure implements Exception {
  /// Creates a typed failure.
  const DocumentSessionFailure({required this.kind, required this.code});

  /// Programmatic failure category.
  final DocumentSessionFailureKind kind;

  /// Stable diagnostic code containing no file or document information.
  final String code;

  @override
  bool operator ==(Object other) {
    return other is DocumentSessionFailure &&
        other.kind == kind &&
        other.code == code;
  }

  @override
  int get hashCode => Object.hash(kind, code);
}
