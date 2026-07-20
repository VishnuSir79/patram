import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/widgets.dart';

/// Plugin-neutral luminance frame used only by live document analysis.
final class CameraFrameData {
  /// Creates an immutable camera analysis frame.
  CameraFrameData({
    required Uint8List luminance,
    required this.width,
    required this.height,
    required this.rowStride,
    required this.rotationDegrees,
    required this.mirrored,
    required this.observedAt,
  }) : luminance = Uint8List.fromList(luminance);

  /// Copied Y plane; it contains no color data.
  final Uint8List luminance;

  /// Source pixel width before orientation is applied.
  final int width;

  /// Source pixel height before orientation is applied.
  final int height;

  /// Bytes between adjacent source rows.
  final int rowStride;

  /// Clockwise rotation needed to match the portrait preview.
  final int rotationDegrees;

  /// Whether the oriented frame must be mirrored to match the preview.
  final bool mirrored;

  /// UTC frame observation time.
  final DateTime observedAt;
}

/// Camera-plugin values required by the repository adapter after initialization.
final class CameraSessionData {
  /// Creates an initialized camera session transfer object.
  CameraSessionData({
    required List<CameraDescription> cameras,
    required this.activeCamera,
    required this.minimumZoom,
    required this.maximumZoom,
    required this.flashAvailable,
    required this.focusPointSupported,
    required this.previewAspectRatio,
  }) : cameras = List.unmodifiable(cameras);

  /// Camera descriptions returned by the plugin.
  final List<CameraDescription> cameras;

  /// Active camera description.
  final CameraDescription activeCamera;

  /// Minimum zoom supported by the active camera.
  final double minimumZoom;

  /// Maximum zoom supported by the active camera.
  final double maximumZoom;

  /// Whether flash control initialized successfully.
  final bool flashAvailable;

  /// Whether the active camera supports point focus.
  final bool focusPointSupported;

  /// Camera preview width-to-height ratio.
  final double previewAspectRatio;
}

/// Narrow adapter boundary around Flutter's camera plugin.
abstract interface class CameraDataSource {
  /// Active plugin controller used only by the preview rendering adapter.
  CameraController? get previewController;

  /// Initializes a camera and its non-recording capture controls.
  Future<CameraSessionData> initialize({String? preferredCameraId});

  /// Captures one still image.
  Future<XFile> capture();

  /// Begins a luminance-only analysis stream for document detection.
  Future<void> startFrameStream(ValueChanged<CameraFrameData> onFrame);

  /// Stops the active analysis stream while keeping the preview initialized.
  Future<void> stopFrameStream();

  /// Applies a plugin flash mode.
  Future<void> setFlashMode(FlashMode mode);

  /// Applies camera zoom.
  Future<void> setZoom(double zoom);

  /// Applies focus and exposure at a normalized preview point.
  Future<void> focusAt(Offset point);

  /// Releases the active camera controller.
  Future<void> pause();

  /// Releases every owned camera resource.
  Future<void> dispose();
}
