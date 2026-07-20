import 'package:patram/features/scanner/domain/entities/scanner_session.dart';
import 'package:patram/features/scanner/domain/repositories/scanner_repository.dart';

/// Starts or reacquires a camera session.
final class StartScanner {
  /// Creates the use case.
  const StartScanner(this._repository);

  final ScannerRepository _repository;

  /// Acquires the preferred camera when available, otherwise the best default.
  Future<ScannerSession> call({String? preferredCameraId}) {
    return _repository.start(preferredCameraId: preferredCameraId);
  }
}

/// Releases camera hardware while the scanner is not visible.
final class PauseScanner {
  /// Creates the use case.
  const PauseScanner(this._repository);

  final ScannerRepository _repository;

  /// Releases the active camera.
  Future<void> call() => _repository.pause();
}
