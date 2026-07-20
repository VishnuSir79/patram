import 'package:patram/features/scanner/domain/entities/scanner_camera.dart';
import 'package:patram/features/scanner/domain/entities/scanner_controls.dart';

/// Active camera capabilities exposed to scanner application logic.
final class ScannerSession {
  /// Creates an initialized scanner session.
  ScannerSession({
    required List<ScannerCamera> cameras,
    required this.activeCamera,
    required this.minimumZoom,
    required this.maximumZoom,
    required this.zoom,
    required this.flashMode,
    required this.flashAvailable,
    required this.focusPointSupported,
    required this.previewAspectRatio,
  }) : cameras = List.unmodifiable(cameras);

  /// Cameras available for explicit switching.
  final List<ScannerCamera> cameras;

  /// Camera currently providing the preview.
  final ScannerCamera activeCamera;

  /// Minimum supported optical/digital zoom level.
  final double minimumZoom;

  /// Maximum supported optical/digital zoom level.
  final double maximumZoom;

  /// Current zoom level.
  final double zoom;

  /// Current flash mode.
  final ScannerFlashMode flashMode;

  /// Whether the current camera is expected to support flash controls.
  final bool flashAvailable;

  /// Whether point-based focus is available on the current camera.
  final bool focusPointSupported;

  /// Width-to-height ratio reported for the camera preview.
  final double previewAspectRatio;

  /// Returns a session with updated control values.
  ScannerSession copyWith({
    double? zoom,
    ScannerFlashMode? flashMode,
    bool? flashAvailable,
  }) {
    return ScannerSession(
      cameras: cameras,
      activeCamera: activeCamera,
      minimumZoom: minimumZoom,
      maximumZoom: maximumZoom,
      zoom: zoom ?? this.zoom,
      flashMode: flashMode ?? this.flashMode,
      flashAvailable: flashAvailable ?? this.flashAvailable,
      focusPointSupported: focusPointSupported,
      previewAspectRatio: previewAspectRatio,
    );
  }
}
