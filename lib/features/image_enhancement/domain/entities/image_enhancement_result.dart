import 'dart:typed_data';

import 'package:patram/features/document_session/domain/entities/session_image.dart';

/// One bounded, transient enhancement preview.
final class ImageEnhancementPreview {
  /// Creates a preview result.
  const ImageEnhancementPreview({
    required this.bytes,
    required this.usedHardwareAcceleration,
  });

  /// Encoded JPEG data bounded by the preview budget.
  final Uint8List bytes;

  /// Whether this rendering used a supported hardware path.
  final bool usedHardwareAcceleration;
}

/// One immutable, full-resolution enhancement derivative.
final class ImageEnhancementOutput {
  /// Creates an output result.
  const ImageEnhancementOutput({
    required this.image,
    required this.usedHardwareAcceleration,
  });

  /// App-private immutable output reference.
  final SessionImageReference image;

  /// Whether this rendering used a supported hardware path.
  final bool usedHardwareAcceleration;
}
