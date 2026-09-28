import 'dart:io';

import 'package:flutter/services.dart';
import 'package:patram/features/scanner/data/datasources/camera_data_source.dart';
import 'package:patram/features/scanner/data/datasources/document_crop_engine.dart';
import 'package:patram/features/scanner/data/datasources/document_detection_engine.dart';
import 'package:patram/features/scanner/domain/entities/document_geometry.dart';

/// On-device OpenCV adapter behind Patram's private Android platform boundary.
final class OpenCvDocumentEngine
    implements DocumentDetectionEngine, DocumentCropEngine {
  /// Creates the adapter.
  const OpenCvDocumentEngine();

  static const _channel = MethodChannel('in.patram.app/document_vision');

  @override
  Future<DetectionEngineResult?> detectFrame(
    CameraFrameData frame, {
    DocumentCorners? regionHint,
  }) async {
    final response = await _channel.invokeMapMethod<String, Object?>(
      'detectFrame',
      <String, Object?>{
        'luminance': frame.luminance,
        'width': frame.width,
        'height': frame.height,
        'rowStride': frame.rowStride,
        'rotationDegrees': frame.rotationDegrees,
        'mirrored': frame.mirrored,
        if (regionHint != null)
          'regionHint': regionHint.points
              .expand((point) => <double>[point.x, point.y])
              .toList(growable: false),
      },
    );
    return _detectionFrom(response);
  }

  @override
  Future<CapturedDetectionData> detectImage(Uri uri) async {
    final response = await _channel.invokeMapMethod<String, Object?>(
      'detectImage',
      <String, Object?>{'path': _filePath(uri)},
    );
    if (response == null) {
      throw const FormatException('Document analysis returned no result.');
    }
    final preview = response['preview'];
    final width = response['width'];
    final height = response['height'];
    if (preview is! Uint8List || width is! int || height is! int) {
      throw const FormatException('Document analysis returned invalid data.');
    }
    return CapturedDetectionData(
      result: _detectionFrom(response),
      imageSize: DocumentImageSize(width: width, height: height),
      previewBytes: preview,
    );
  }

  @override
  Future<CropEngineResult> correct({
    required Uri originalUri,
    required DocumentCorners corners,
    required int quarterTurns,
  }) async {
    final response = await _channel.invokeMapMethod<String, Object?>(
      'correctPerspective',
      <String, Object?>{
        'path': _filePath(originalUri),
        'corners': corners.points
            .expand((point) => <double>[point.x, point.y])
            .toList(growable: false),
        'quarterTurns': quarterTurns,
      },
    );
    if (response == null) {
      throw const FormatException('Perspective correction returned no result.');
    }
    final path = response['path'];
    final width = response['width'];
    final height = response['height'];
    if (path is! String || width is! int || height is! int) {
      throw const FormatException(
        'Perspective correction returned invalid data.',
      );
    }
    return CropEngineResult(
      uri: Uri.file(path),
      imageSize: DocumentImageSize(width: width, height: height),
    );
  }

  @override
  Future<void> discard(Uri uri) async {
    if (uri.scheme != 'file') {
      return;
    }
    final file = File(uri.toFilePath());
    if (await file.exists()) {
      await file.delete();
    }
  }

  DetectionEngineResult? _detectionFrom(Map<String, Object?>? response) {
    if (response == null || response['detected'] != true) {
      return null;
    }
    final rawCorners = response['corners'];
    final confidence = response['confidence'];
    if (rawCorners is! List<Object?> ||
        rawCorners.length != 8 ||
        confidence is! double) {
      throw const FormatException('Document detection returned invalid data.');
    }
    final values = rawCorners
        .map((value) {
          if (value is! num) {
            throw const FormatException('A document corner was invalid.');
          }
          return value.toDouble();
        })
        .toList(growable: false);
    return DetectionEngineResult(
      corners: DocumentCorners(
        topLeft: NormalizedPoint.clamped(x: values[0], y: values[1]),
        topRight: NormalizedPoint.clamped(x: values[2], y: values[3]),
        bottomRight: NormalizedPoint.clamped(x: values[4], y: values[5]),
        bottomLeft: NormalizedPoint.clamped(x: values[6], y: values[7]),
      ),
      confidence: confidence.clamp(0, 1),
    );
  }

  String _filePath(Uri uri) {
    if (uri.scheme != 'file') {
      throw const FormatException('Only app-local file images are supported.');
    }
    return uri.toFilePath();
  }
}
