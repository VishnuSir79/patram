import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:patram/features/scanner/data/datasources/camera_data_source.dart';

/// Production camera adapter backed by Flutter's endorsed CameraX implementation.
final class CameraPluginDataSource implements CameraDataSource {
  static const _minimumFrameDeliveryInterval = Duration(milliseconds: 160);

  CameraController? _controller;
  List<CameraDescription>? _knownCameras;
  DateTime? _lastFrameDeliveredAt;
  bool _analysisConsumerBusy = false;

  @override
  CameraController? get previewController => _controller;

  @override
  Future<CameraSessionData> initialize({String? preferredCameraId}) async {
    final cameras = _knownCameras ?? await availableCameras();
    if (cameras.isEmpty) {
      throw CameraException(
        'NoCameraAvailable',
        'No camera is available on this device.',
      );
    }
    _knownCameras = List<CameraDescription>.unmodifiable(cameras);

    final camera = _selectCamera(cameras, preferredCameraId);
    await pause();

    final controller = CameraController(
      camera,
      ResolutionPreset.veryHigh,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.yuv420,
    );

    try {
      await controller.initialize();
      await controller.lockCaptureOrientation(DeviceOrientation.portraitUp);
      await _enableAutoControls(controller);
      final flashAvailable = await _disableFlash(controller);
      final zoomLimits = await Future.wait<double>([
        controller.getMinZoomLevel(),
        controller.getMaxZoomLevel(),
      ]);
      final minimumZoom = zoomLimits[0];
      final maximumZoom = zoomLimits[1];
      _controller = controller;

      return CameraSessionData(
        cameras: cameras,
        activeCamera: camera,
        minimumZoom: minimumZoom,
        maximumZoom: maximumZoom,
        flashAvailable: flashAvailable,
        focusPointSupported: controller.value.focusPointSupported,
        previewAspectRatio: controller.value.aspectRatio,
      );
    } on Object {
      await controller.dispose();
      rethrow;
    }
  }

  @override
  Future<XFile> capture() {
    return _initializedController.takePicture();
  }

  @override
  Future<void> startFrameStream(
    Future<void> Function(CameraFrameData frame) onFrame,
  ) async {
    final controller = _initializedController;
    if (controller.value.isStreamingImages) {
      return;
    }

    await controller.startImageStream((image) {
      if (image.planes.isEmpty || _analysisConsumerBusy) {
        return;
      }
      final observedAt = DateTime.now().toUtc();
      final previousDelivery = _lastFrameDeliveredAt;
      if (previousDelivery != null &&
          observedAt.difference(previousDelivery) <
              _minimumFrameDeliveryInterval) {
        return;
      }
      _lastFrameDeliveredAt = observedAt;
      final plane = image.planes.first;
      _analysisConsumerBusy = true;
      final frame = CameraFrameData(
        luminance: plane.bytes,
        width: image.width,
        height: image.height,
        rowStride: plane.bytesPerRow,
        rotationDegrees: controller.description.sensorOrientation,
        mirrored:
            controller.description.lensDirection == CameraLensDirection.front,
        observedAt: observedAt,
      );
      unawaited(
        onFrame(frame).whenComplete(() {
          _analysisConsumerBusy = false;
        }),
      );
    });
  }

  @override
  Future<void> stopFrameStream() async {
    final controller = _controller;
    if (controller != null && controller.value.isStreamingImages) {
      await controller.stopImageStream();
    }
    _lastFrameDeliveredAt = null;
  }

  @override
  Future<void> setFlashMode(FlashMode mode) {
    return _initializedController.setFlashMode(mode);
  }

  @override
  Future<void> setZoom(double zoom) {
    return _initializedController.setZoomLevel(zoom);
  }

  @override
  Future<void> focusAt(Offset point) async {
    final controller = _initializedController;
    if (controller.value.focusPointSupported) {
      await controller.setFocusPoint(point);
    }
    if (controller.value.exposurePointSupported) {
      await controller.setExposurePoint(point);
    }
    await _trySetAutoFocus(controller);
  }

  @override
  Future<void> pause() async {
    final controller = _controller;
    _controller = null;
    if (controller != null && controller.value.isStreamingImages) {
      await controller.stopImageStream();
    }
    await controller?.dispose();
  }

  @override
  Future<void> dispose() => pause();

  CameraController get _initializedController {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      throw CameraException(
        'CameraNotInitialized',
        'The camera is not initialized.',
      );
    }
    return controller;
  }

  CameraDescription _selectCamera(
    List<CameraDescription> cameras,
    String? preferredCameraId,
  ) {
    if (preferredCameraId != null) {
      for (final camera in cameras) {
        if (camera.name == preferredCameraId) {
          return camera;
        }
      }
    }

    for (final camera in cameras) {
      if (camera.lensDirection == CameraLensDirection.back) {
        return camera;
      }
    }
    return cameras.first;
  }

  Future<void> _enableAutoControls(CameraController controller) async {
    await _trySetAutoFocus(controller);
    try {
      await controller.setExposureMode(ExposureMode.auto);
    } on CameraException {
      return;
    }
  }

  Future<void> _trySetAutoFocus(CameraController controller) async {
    try {
      await controller.setFocusMode(FocusMode.auto);
    } on CameraException {
      return;
    }
  }

  Future<bool> _disableFlash(CameraController controller) async {
    try {
      await controller.setFlashMode(FlashMode.off);
      return true;
    } on CameraException {
      return false;
    }
  }
}
