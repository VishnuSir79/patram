/// Origin of a raw page entering the scanner workflow.
enum CapturedPageSource { camera, gallery }

/// A raw, local page captured or selected by the user.
///
/// This source-neutral contract is the handoff point for future page
/// preparation and OCR stages. It deliberately contains no detection, crop,
/// enhancement, or recognition result.
final class CapturedPage {
  /// Creates a raw page reference.
  const CapturedPage({
    required this.uri,
    required this.source,
    required this.createdAt,
  });

  /// Local URI returned by the platform adapter.
  final Uri uri;

  /// User-selected source of the page.
  final CapturedPageSource source;

  /// UTC time at which Patram accepted the raw page.
  final DateTime createdAt;
}
