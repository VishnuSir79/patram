/// Sanitized categories of scanner failure understood by application logic.
enum ScannerFailureKind {
  permissionDenied,
  permissionRestricted,
  noCamera,
  cameraUnavailable,
  captureFailed,
  importFailed,
  controlUnavailable,
  detectionFailed,
  cropFailed,
  storageFailed,
  documentLimitReached,
}

/// A plugin-independent scanner failure.
final class ScannerFailure implements Exception {
  /// Creates a sanitized failure with a stable diagnostic code.
  const ScannerFailure({required this.kind, required this.code});

  /// User-outcome category.
  final ScannerFailureKind kind;

  /// Stable non-sensitive code suitable for local diagnostics.
  final String code;

  @override
  String toString() => 'ScannerFailure($code)';
}
