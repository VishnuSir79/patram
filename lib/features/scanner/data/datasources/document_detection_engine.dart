import 'dart:typed_data';

import 'package:patram/features/scanner/data/datasources/camera_data_source.dart';
import 'package:patram/features/scanner/domain/entities/document_geometry.dart';

/// Detection result produced by an image-processing implementation.
final class DetectionEngineResult {
  /// Creates a geometric result.
  const DetectionEngineResult({
    required this.corners,
    required this.confidence,
  });

  /// Ordered normalized corners.
  final DocumentCorners corners;

  /// Relative geometric proposal quality.
  final double confidence;
}

/// Captured-image detection data required by the review workflow.
final class CapturedDetectionData {
  /// Creates captured detection data.
  const CapturedDetectionData({
    required this.imageSize,
    required this.previewBytes,
    this.result,
  });

  /// Detected corners, or null when the user must position them manually.
  final DetectionEngineResult? result;

  /// Oriented original image dimensions.
  final DocumentImageSize imageSize;

  /// Bounded encoded preview.
  final Uint8List previewBytes;
}

/// Low-level replaceable document-detection engine.
abstract interface class DocumentDetectionEngine {
  /// Detects a page in a luminance camera frame.
  ///
  /// [regionHint] is the last stabilized proposal. Engines may use it to
  /// constrain subsequent analysis while still returning full-frame
  /// normalized coordinates.
  Future<DetectionEngineResult?> detectFrame(
    CameraFrameData frame, {
    DocumentCorners? regionHint,
  });

  /// Detects a page in an original image and creates a bounded preview.
  Future<CapturedDetectionData> detectImage(Uri uri);
}
