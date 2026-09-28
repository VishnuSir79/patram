import 'package:flutter/services.dart';
import 'package:patram/features/document_session/domain/entities/session_image.dart';
import 'package:patram/features/image_enhancement/data/datasources/image_enhancement_engine.dart';
import 'package:patram/features/image_enhancement/domain/entities/image_enhancement_failure.dart';
import 'package:patram/features/image_enhancement/domain/entities/image_enhancement_result.dart';

/// OpenCV-backed engine whose native work runs outside Flutter's UI isolate.
final class OpenCvImageEnhancementEngine implements ImageEnhancementEngine {
  /// Creates the engine with an injectable platform channel.
  const OpenCvImageEnhancementEngine({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel(_channelName);

  static const _channelName = 'in.patram.app/document_vision';
  final MethodChannel _channel;

  @override
  Future<ImageEnhancementPreview> renderPreview({
    required SessionImageReference source,
    required SessionEnhancementFilter filter,
    required SessionEnhancementParameters parameters,
    required int maximumDimension,
  }) async {
    try {
      final result = await _channel.invokeMapMethod<String, Object?>(
        'enhancePreview',
        _arguments(
          source: source,
          filter: filter,
          parameters: parameters,
          maximumDimension: maximumDimension,
        ),
      );
      final bytes = result?['bytes'];
      final pipeline = result?['pipeline'];
      final accelerated = result?['hardwareAccelerated'];
      if (bytes is! Uint8List ||
          pipeline != filter.name ||
          accelerated is! bool) {
        throw const ImageEnhancementFailure(
          kind: ImageEnhancementFailureKind.invalidResult,
          code: 'image_enhancement_invalid_preview',
        );
      }
      return ImageEnhancementPreview(
        bytes: bytes,
        usedHardwareAcceleration: accelerated,
      );
    } on ImageEnhancementFailure {
      rethrow;
    } on PlatformException catch (error) {
      throw _platformFailure(error);
    }
  }

  @override
  Future<ImageEnhancementOutput> renderOutput({
    required SessionImageReference source,
    required SessionEnhancementFilter filter,
    required SessionEnhancementParameters parameters,
  }) async {
    try {
      final result = await _channel.invokeMapMethod<String, Object?>(
        'applyEnhancement',
        _arguments(source: source, filter: filter, parameters: parameters),
      );
      final path = result?['path'];
      final width = result?['width'];
      final height = result?['height'];
      final pipeline = result?['pipeline'];
      final accelerated = result?['hardwareAccelerated'];
      if (path is! String ||
          width is! int ||
          height is! int ||
          width <= 0 ||
          height <= 0 ||
          pipeline != filter.name ||
          accelerated is! bool) {
        throw const ImageEnhancementFailure(
          kind: ImageEnhancementFailureKind.invalidResult,
          code: 'image_enhancement_invalid_output',
        );
      }
      return ImageEnhancementOutput(
        image: SessionImageReference(
          uri: Uri.file(path),
          width: width,
          height: height,
        ),
        usedHardwareAcceleration: accelerated,
      );
    } on ImageEnhancementFailure {
      rethrow;
    } on PlatformException catch (error) {
      throw _platformFailure(error);
    }
  }

  @override
  Future<void> commitOutput(SessionImageReference output) async {
    try {
      final committed = await _channel.invokeMethod<bool>('commitEnhancement', {
        'path': _filePath(output),
      });
      if (committed != true) {
        throw const ImageEnhancementFailure(
          kind: ImageEnhancementFailureKind.invalidResult,
          code: 'image_enhancement_commit_rejected',
        );
      }
    } on ImageEnhancementFailure {
      rethrow;
    } on PlatformException catch (error) {
      throw _platformFailure(error);
    }
  }

  @override
  Future<void> discardOutput(SessionImageReference output) async {
    try {
      await _channel.invokeMethod<void>('discardEnhancement', {
        'path': _filePath(output),
      });
    } on PlatformException catch (error) {
      throw _platformFailure(error);
    }
  }

  Map<String, Object> _arguments({
    required SessionImageReference source,
    required SessionEnhancementFilter filter,
    required SessionEnhancementParameters parameters,
    int? maximumDimension,
  }) {
    return <String, Object>{
      'path': _filePath(source),
      'filter': filter.name,
      'adaptiveContrast': parameters.adaptiveContrast,
      'adaptiveBrightness': parameters.adaptiveBrightness,
      'shadowRemoval': parameters.shadowRemoval,
      'highlightRecovery': parameters.highlightRecovery,
      'noiseReduction': parameters.noiseReduction,
      'backgroundWhitening': parameters.backgroundWhitening,
      'sharpening': parameters.sharpening,
      'colorSaturation': parameters.colorSaturation,
      'deskewDegrees': parameters.deskewDegrees,
      'maximumDimension': ?maximumDimension,
    };
  }

  String _filePath(SessionImageReference image) {
    if (image.uri.scheme != 'file') {
      throw const ImageEnhancementFailure(
        kind: ImageEnhancementFailureKind.invalidSource,
        code: 'image_enhancement_source_not_local',
      );
    }
    return image.uri.toFilePath();
  }

  ImageEnhancementFailure _platformFailure(PlatformException error) {
    final kind = error.code == 'image_source_unavailable'
        ? ImageEnhancementFailureKind.sourceUnavailable
        : ImageEnhancementFailureKind.processingFailed;
    return ImageEnhancementFailure(
      kind: kind,
      code: error.code == 'image_source_unavailable'
          ? 'image_enhancement_source_unavailable'
          : 'image_enhancement_processing_failed',
    );
  }
}
