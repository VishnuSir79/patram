import 'dart:typed_data';

import 'package:patram/features/scanner/domain/entities/document_geometry.dart';

/// User-facing interpretation of geometric detection quality.
enum DetectionStrength { searching, weak, good, strong }

/// A time-bounded document-boundary proposal.
final class DocumentDetection {
  /// Creates a detection result.
  const DocumentDetection({
    required this.confidence,
    required this.observedAt,
    this.corners,
  }) : assert(confidence >= 0 && confidence <= 1);

  /// Creates a no-document observation.
  const DocumentDetection.none({required this.observedAt})
    : confidence = 0,
      corners = null;

  /// Proposed corners, or null when no credible page is visible.
  final DocumentCorners? corners;

  /// Relative geometric proposal quality, not a content-accuracy claim.
  final double confidence;

  /// UTC time at which the source frame was observed.
  final DateTime observedAt;

  /// Whether a credible document proposal is available.
  bool get isDetected => corners != null;

  /// Coarse confidence copy that avoids presenting a fabricated percentage.
  DetectionStrength get strength {
    if (corners == null) {
      return DetectionStrength.searching;
    }
    if (confidence >= 0.78) {
      return DetectionStrength.strong;
    }
    if (confidence >= 0.56) {
      return DetectionStrength.good;
    }
    return DetectionStrength.weak;
  }
}

/// High-resolution detection output plus a bounded review preview.
final class DetectedDocument {
  /// Creates captured-image analysis.
  DetectedDocument({
    required this.detection,
    required this.imageSize,
    required Uint8List previewBytes,
  }) : previewBytes = Uint8List.fromList(previewBytes);

  /// Boundary proposal made from the original captured image.
  final DocumentDetection detection;

  /// Original image dimensions after metadata orientation is applied.
  final DocumentImageSize imageSize;

  /// Bounded JPEG used by the manual crop UI instead of the full image.
  final Uint8List previewBytes;
}
