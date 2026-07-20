import 'package:patram/features/scanner/domain/entities/document_detection.dart';
import 'package:patram/features/scanner/domain/repositories/document_detection_repository.dart';

/// Exposes stabilized detection observations to application state.
final class ObserveDocumentDetections {
  /// Creates the use case.
  const ObserveDocumentDetections(this._repository);

  final DocumentDetectionRepository _repository;

  /// Returns the repository-owned broadcast stream.
  Stream<DocumentDetection> call() => _repository.liveDetections;
}

/// Starts live document analysis for the active camera.
final class StartLiveDocumentDetection {
  /// Creates the use case.
  const StartLiveDocumentDetection(this._repository);

  final DocumentDetectionRepository _repository;

  /// Starts bounded-rate detection.
  Future<void> call() => _repository.startLiveDetection();
}

/// Stops live document analysis without releasing the camera preview.
final class StopLiveDocumentDetection {
  /// Creates the use case.
  const StopLiveDocumentDetection(this._repository);

  final DocumentDetectionRepository _repository;

  /// Stops detection.
  Future<void> call() => _repository.stopLiveDetection();
}
