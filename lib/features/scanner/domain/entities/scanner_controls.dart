/// Flash modes supported by Patram's camera boundary.
enum ScannerFlashMode { off, auto, always, torch }

/// A normalized point inside the camera preview.
final class ScannerFocusPoint {
  /// Creates a focus point whose coordinates are between zero and one.
  const ScannerFocusPoint({required this.x, required this.y})
    : assert(x >= 0 && x <= 1),
      assert(y >= 0 && y <= 1);

  /// Horizontal normalized coordinate.
  final double x;

  /// Vertical normalized coordinate.
  final double y;
}
