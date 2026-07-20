/// Physical direction of a camera available to the scanner.
enum ScannerLensDirection { back, front, external }

/// Platform-neutral description of a camera that Patram can use.
final class ScannerCamera {
  /// Creates a camera description.
  const ScannerCamera({
    required this.id,
    required this.lensDirection,
    required this.sensorOrientation,
  });

  /// Stable identifier supplied by the active camera adapter.
  final String id;

  /// Physical lens direction.
  final ScannerLensDirection lensDirection;

  /// Sensor rotation in degrees relative to the device's natural orientation.
  final int sensorOrientation;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is ScannerCamera &&
            other.id == id &&
            other.lensDirection == lensDirection &&
            other.sensorOrientation == sensorOrientation;
  }

  @override
  int get hashCode => Object.hash(id, lensDirection, sensorOrientation);
}
