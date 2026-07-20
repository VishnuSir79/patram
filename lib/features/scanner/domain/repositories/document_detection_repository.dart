import 'package:patram/features/scanner/domain/entities/captured_page.dart';
import 'package:patram/features/scanner/domain/entities/document_detection.dart';

/// Replaceable boundary for live and captured-image document detection.
abstract interface class DocumentDetectionRepository {
  /// Stabilized live boundary proposals.
  Stream<DocumentDetection> get liveDetections;

  /// Starts bounded-rate analysis of the active camera stream.
  Future<void> startLiveDetection();

  /// Stops camera-frame analysis and releases its stream consumer.
  Future<void> stopLiveDetection();

  /// Analyzes the original high-resolution image and creates a review preview.
  Future<DetectedDocument> detectCapturedDocument(CapturedPage page);

  /// Releases detection resources.
  Future<void> dispose();
}
