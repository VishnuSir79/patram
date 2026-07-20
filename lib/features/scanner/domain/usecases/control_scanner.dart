import 'package:patram/features/scanner/domain/entities/scanner_controls.dart';
import 'package:patram/features/scanner/domain/entities/scanner_session.dart';
import 'package:patram/features/scanner/domain/repositories/scanner_repository.dart';

/// Switches to the next available physical camera.
final class SwitchScannerCamera {
  /// Creates the use case.
  const SwitchScannerCamera(this._repository);

  final ScannerRepository _repository;

  /// Reacquires the next camera and returns its capabilities.
  Future<ScannerSession> call(ScannerSession session) {
    if (session.cameras.length < 2) {
      return Future.value(session);
    }

    final currentIndex = session.cameras.indexOf(session.activeCamera);
    final nextIndex = (currentIndex + 1) % session.cameras.length;
    return _repository.start(preferredCameraId: session.cameras[nextIndex].id);
  }
}

/// Toggles continuous illumination for the active camera.
final class ToggleScannerFlash {
  /// Creates the use case.
  const ToggleScannerFlash(this._repository);

  final ScannerRepository _repository;

  /// Applies the next flash state and returns it.
  Future<ScannerFlashMode> call(ScannerFlashMode currentMode) async {
    final nextMode = currentMode == ScannerFlashMode.torch
        ? ScannerFlashMode.off
        : ScannerFlashMode.torch;
    await _repository.setFlashMode(nextMode);
    return nextMode;
  }
}

/// Changes camera zoom within the active session's supported range.
final class SetScannerZoom {
  /// Creates the use case.
  const SetScannerZoom(this._repository);

  final ScannerRepository _repository;

  /// Applies and returns the safely bounded zoom level.
  Future<double> call(ScannerSession session, double requestedZoom) async {
    final zoom = requestedZoom.clamp(session.minimumZoom, session.maximumZoom);
    await _repository.setZoom(zoom);
    return zoom;
  }
}

/// Requests auto focus and exposure at a user-selected point.
final class FocusScannerAtPoint {
  /// Creates the use case.
  const FocusScannerAtPoint(this._repository);

  final ScannerRepository _repository;

  /// Applies the normalized focus point.
  Future<void> call(ScannerFocusPoint point) => _repository.focusAt(point);
}
