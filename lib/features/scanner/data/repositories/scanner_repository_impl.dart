import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:patram/features/scanner/data/datasources/camera_data_source.dart';
import 'package:patram/features/scanner/data/datasources/gallery_data_source.dart';
import 'package:patram/features/scanner/domain/entities/captured_page.dart';
import 'package:patram/features/scanner/domain/entities/scanner_camera.dart';
import 'package:patram/features/scanner/domain/entities/scanner_controls.dart';
import 'package:patram/features/scanner/domain/entities/scanner_failure.dart';
import 'package:patram/features/scanner/domain/entities/scanner_session.dart';
import 'package:patram/features/scanner/domain/repositories/scanner_repository.dart';

/// Production scanner repository that translates plugin values into domain values.
final class ScannerRepositoryImpl implements ScannerRepository {
  /// Creates the repository from replaceable camera and gallery adapters.
  ScannerRepositoryImpl(
    this._cameraDataSource,
    this._galleryDataSource,
    this._clock,
  );

  final CameraDataSource _cameraDataSource;
  final GalleryDataSource _galleryDataSource;
  final DateTime Function() _clock;

  @override
  Future<ScannerSession> start({String? preferredCameraId}) async {
    try {
      final data = await _cameraDataSource.initialize(
        preferredCameraId: preferredCameraId,
      );
      final cameras = data.cameras.map(_mapCamera).toList(growable: false);

      return ScannerSession(
        cameras: cameras,
        activeCamera: _mapCamera(data.activeCamera),
        minimumZoom: data.minimumZoom,
        maximumZoom: data.maximumZoom,
        zoom: data.minimumZoom,
        flashMode: ScannerFlashMode.off,
        flashAvailable: data.flashAvailable,
        focusPointSupported: data.focusPointSupported,
        previewAspectRatio: data.previewAspectRatio,
      );
    } on CameraException catch (error) {
      throw _mapCameraFailure(
        error,
        fallbackKind: ScannerFailureKind.cameraUnavailable,
        fallbackCode: 'camera_start_failed',
      );
    }
  }

  @override
  Future<void> pause() async {
    try {
      await _cameraDataSource.pause();
    } on CameraException {
      throw const ScannerFailure(
        kind: ScannerFailureKind.cameraUnavailable,
        code: 'camera_pause_failed',
      );
    }
  }

  @override
  Future<void> setFlashMode(ScannerFlashMode mode) async {
    try {
      await _cameraDataSource.setFlashMode(_mapFlashMode(mode));
    } on CameraException {
      throw const ScannerFailure(
        kind: ScannerFailureKind.controlUnavailable,
        code: 'flash_unavailable',
      );
    }
  }

  @override
  Future<void> setZoom(double zoom) async {
    try {
      await _cameraDataSource.setZoom(zoom);
    } on CameraException {
      throw const ScannerFailure(
        kind: ScannerFailureKind.controlUnavailable,
        code: 'zoom_unavailable',
      );
    }
  }

  @override
  Future<void> focusAt(ScannerFocusPoint point) async {
    try {
      await _cameraDataSource.focusAt(Offset(point.x, point.y));
    } on CameraException {
      throw const ScannerFailure(
        kind: ScannerFailureKind.controlUnavailable,
        code: 'focus_unavailable',
      );
    }
  }

  @override
  Future<CapturedPage> capturePage() async {
    try {
      final file = await _cameraDataSource.capture();
      return _mapPage(file.path, CapturedPageSource.camera);
    } on CameraException catch (error) {
      throw _mapCameraFailure(
        error,
        fallbackKind: ScannerFailureKind.captureFailed,
        fallbackCode: 'capture_failed',
      );
    }
  }

  @override
  Future<CapturedPage?> importPage() async {
    try {
      final file = await _galleryDataSource.pickPage();
      return file == null
          ? null
          : _mapPage(file.path, CapturedPageSource.gallery);
    } on PlatformException {
      throw const ScannerFailure(
        kind: ScannerFailureKind.importFailed,
        code: 'gallery_import_failed',
      );
    }
  }

  @override
  Future<CapturedPage?> recoverInterruptedImport() async {
    try {
      final file = await _galleryDataSource.recoverInterruptedPick();
      return file == null
          ? null
          : _mapPage(file.path, CapturedPageSource.gallery);
    } on PlatformException {
      throw const ScannerFailure(
        kind: ScannerFailureKind.importFailed,
        code: 'gallery_recovery_failed',
      );
    }
  }

  @override
  Future<void> dispose() => _cameraDataSource.dispose();

  CapturedPage _mapPage(String path, CapturedPageSource source) {
    return CapturedPage(
      uri: Uri.file(path),
      source: source,
      createdAt: _clock().toUtc(),
    );
  }

  ScannerCamera _mapCamera(CameraDescription camera) {
    return ScannerCamera(
      id: camera.name,
      lensDirection: switch (camera.lensDirection) {
        CameraLensDirection.back => ScannerLensDirection.back,
        CameraLensDirection.front => ScannerLensDirection.front,
        CameraLensDirection.external => ScannerLensDirection.external,
      },
      sensorOrientation: camera.sensorOrientation,
    );
  }

  FlashMode _mapFlashMode(ScannerFlashMode mode) {
    return switch (mode) {
      ScannerFlashMode.off => FlashMode.off,
      ScannerFlashMode.auto => FlashMode.auto,
      ScannerFlashMode.always => FlashMode.always,
      ScannerFlashMode.torch => FlashMode.torch,
    };
  }

  ScannerFailure _mapCameraFailure(
    CameraException error, {
    required ScannerFailureKind fallbackKind,
    required String fallbackCode,
  }) {
    return switch (error.code) {
      'CameraAccessDenied' ||
      'CameraAccessDeniedWithoutPrompt' => const ScannerFailure(
        kind: ScannerFailureKind.permissionDenied,
        code: 'camera_permission_denied',
      ),
      'CameraAccessRestricted' => const ScannerFailure(
        kind: ScannerFailureKind.permissionRestricted,
        code: 'camera_permission_restricted',
      ),
      'NoCameraAvailable' => const ScannerFailure(
        kind: ScannerFailureKind.noCamera,
        code: 'no_camera_available',
      ),
      _ => ScannerFailure(kind: fallbackKind, code: fallbackCode),
    };
  }
}
