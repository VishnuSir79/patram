import 'package:patram/features/scanner/domain/entities/captured_page.dart';
import 'package:patram/features/scanner/domain/entities/scanner_controls.dart';
import 'package:patram/features/scanner/domain/entities/scanner_session.dart';

/// Application-facing boundary for camera and user-selected page input.
abstract interface class ScannerRepository {
  /// Acquires a camera and returns its active capabilities.
  Future<ScannerSession> start({String? preferredCameraId});

  /// Releases active camera hardware while preserving no hardware state.
  Future<void> pause();

  /// Applies a flash mode to the active camera.
  Future<void> setFlashMode(ScannerFlashMode mode);

  /// Applies a bounded zoom level to the active camera.
  Future<void> setZoom(double zoom);

  /// Requests auto focus and exposure at a normalized preview point.
  Future<void> focusAt(ScannerFocusPoint point);

  /// Captures one raw page into plugin-managed local staging.
  Future<CapturedPage> capturePage();

  /// Opens a system-mediated image picker and returns the selected page.
  Future<CapturedPage?> importPage();

  /// Recovers an image-picker result after Android recreated the activity.
  Future<CapturedPage?> recoverInterruptedImport();

  /// Permanently releases repository-owned platform resources.
  Future<void> dispose();
}
