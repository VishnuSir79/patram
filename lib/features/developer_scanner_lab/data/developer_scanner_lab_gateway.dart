import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:patram/features/developer_scanner_lab/domain/entities/developer_scanner_lab_models.dart';
import 'package:patram/features/developer_scanner_lab/presentation/providers/developer_scanner_lab_state.dart';
import 'package:patram/features/document_session/domain/entities/session_image.dart';
import 'package:patram/features/ocr/data/datasources/ml_kit_ocr_data_source.dart';
import 'package:patram/features/ocr/data/datasources/ocr_data_source.dart';
import 'package:patram/features/scanner/domain/entities/document_geometry.dart';

abstract interface class DeveloperScannerLabGateway {
  Future<String?> pickCameraImage();

  Future<String?> pickGalleryImage();

  Future<DeveloperLabSource> loadSource(String path);

  Future<DeveloperGeometryResult> analyzeGeometry(
    DeveloperGeometryControls controls,
  );

  Future<DeveloperEnhancementResult> enhance(
    DeveloperLabFilter filter,
    SessionEnhancementParameters parameters,
  );

  Future<DeveloperOcrResult> runOcr(String sourcePath);

  Future<String> exportDebugBundle(DeveloperScannerLabState state);

  Future<void> clear();
}

final class PlatformDeveloperScannerLabGateway
    implements DeveloperScannerLabGateway {
  PlatformDeveloperScannerLabGateway({
    MethodChannel? channel,
    ImagePicker? imagePicker,
    OcrDataSource? ocr,
  }) : _channel = channel ?? const MethodChannel(_channelName),
       _imagePicker = imagePicker ?? ImagePicker(),
       _ocr = ocr ?? MlKitOcrDataSource();

  static const _channelName = 'in.patram.app/developer_scanner_lab';
  final MethodChannel _channel;
  final ImagePicker _imagePicker;
  final OcrDataSource _ocr;

  @override
  Future<String?> pickCameraImage() async {
    final selected = await _imagePicker.pickImage(
      source: ImageSource.camera,
      requestFullMetadata: false,
    );
    return selected?.path;
  }

  @override
  Future<String?> pickGalleryImage() async {
    final selected = await _imagePicker.pickImage(
      source: ImageSource.gallery,
      requestFullMetadata: false,
    );
    return selected?.path;
  }

  @override
  Future<DeveloperLabSource> loadSource(String path) async {
    final result = await _channel.invokeMapMethod<String, Object?>(
      'loadSource',
      <String, Object>{'path': path},
    );
    return DeveloperLabSource(
      path: _string(result, 'path'),
      width: _positiveInt(result, 'width'),
      height: _positiveInt(result, 'height'),
      previewBytes: _bytes(result, 'bytes'),
    );
  }

  @override
  Future<DeveloperGeometryResult> analyzeGeometry(
    DeveloperGeometryControls controls,
  ) async {
    final result = await _channel.invokeMapMethod<String, Object?>(
      'analyzeGeometry',
      controls.toArguments(),
    );
    final rawCorners = result?['corners'];
    DocumentCorners? corners;
    if (rawCorners case final List<Object?> values when values.length == 8) {
      final points = values.map(_double).toList(growable: false);
      corners = DocumentCorners(
        topLeft: NormalizedPoint.clamped(x: points[0], y: points[1]),
        topRight: NormalizedPoint.clamped(x: points[2], y: points[3]),
        bottomRight: NormalizedPoint.clamped(x: points[4], y: points[5]),
        bottomLeft: NormalizedPoint.clamped(x: points[6], y: points[7]),
      );
    }
    final perspective = result?['perspectiveBytes'];
    final rawCandidates = result?['candidateDiagnostics'];
    final candidates = rawCandidates is List<Object?>
        ? rawCandidates
              .whereType<Map<Object?, Object?>>()
              .map(
                (candidate) => DeveloperGeometryCandidateDiagnostic(
                  confidences: DeveloperGeometryConfidences.fromMap(candidate),
                  score: _double(candidate['score']),
                  textDensity: _double(candidate['textDensity']),
                  paperProbability: _double(candidate['paperProbability']),
                  marginQuietness: _double(candidate['marginQuietness']),
                  borderConfidence: _double(candidate['borderConfidence']),
                  temporalStability: _double(candidate['temporalStability']),
                  edgeDensity: _double(candidate['edgeDensity']),
                  rectangularity: _double(candidate['rectangularity']),
                  aspectRatioScore: _double(candidate['aspectRatioScore']),
                  areaRatio: _double(candidate['areaRatio']),
                  fallback: candidate['fallback'] == true,
                  rejectionReason: candidate['rejectionReason'] is String
                      ? candidate['rejectionReason']! as String
                      : 'none',
                ),
              )
              .toList(growable: false)
        : const <DeveloperGeometryCandidateDiagnostic>[];
    return DeveloperGeometryResult(
      confidences: DeveloperGeometryConfidences.fromMap(result!),
      corners: corners,
      confidence: _double(result?['confidence']),
      detectionTimeMs: _double(result?['detectionTimeMs']),
      edgeBytes: _bytes(result, 'edgeBytes'),
      maskBytes: _bytes(result, 'maskBytes'),
      perspectiveBytes: perspective is Uint8List ? perspective : null,
      illuminationBytes: _bytes(result, 'illuminationBytes'),
      candidateContoursBytes: _bytes(result, 'candidateContoursBytes'),
      winningPolygonBytes: _bytes(result, 'winningPolygonBytes'),
      candidates: candidates,
    );
  }

  @override
  Future<DeveloperEnhancementResult> enhance(
    DeveloperLabFilter filter,
    SessionEnhancementParameters parameters,
  ) async {
    final result = await _channel
        .invokeMapMethod<String, Object?>('enhance', <String, Object>{
          'filter': filter.filter.name,
          'adaptiveContrast': parameters.adaptiveContrast,
          'adaptiveBrightness': parameters.adaptiveBrightness,
          'shadowRemoval': parameters.shadowRemoval,
          'highlightRecovery': parameters.highlightRecovery,
          'noiseReduction': parameters.noiseReduction,
          'backgroundWhitening': parameters.backgroundWhitening,
          'sharpening': parameters.sharpening,
          'colorSaturation': parameters.colorSaturation,
          'deskewDegrees': parameters.deskewDegrees,
        });
    final ocrInput = result?['ocrInputBytes'];
    return DeveloperEnhancementResult(
      bytes: _bytes(result, 'bytes'),
      processingTimeMs: _double(result?['enhancementTimeMs']),
      ocrInputBytes: ocrInput is Uint8List ? ocrInput : null,
    );
  }

  @override
  Future<DeveloperOcrResult> runOcr(String sourcePath) async {
    final stopwatch = Stopwatch()..start();
    final requestId = 'scanner-lab-${DateTime.now().microsecondsSinceEpoch}';
    final output = await _ocr.recognize(
      requestId: requestId,
      path: sourcePath,
      rotationDegrees: 0,
    );
    stopwatch.stop();
    return DeveloperOcrResult(
      text: output.text,
      confidence: output.confidence,
      languages: output.languages.toSet(),
      processingTimeMs: stopwatch.elapsedMicroseconds / 1000,
    );
  }

  @override
  Future<String> exportDebugBundle(DeveloperScannerLabState state) async {
    final source = state.source;
    if (source == null ||
        state.filterPreviews.isEmpty ||
        state.ocrText == null) {
      throw StateError('Scanner Lab has no rendered image to export.');
    }
    final now = DateTime.now();
    final folderName = _folderName(now);
    final corners = state.corners?.points
        .map((point) => <String, double>{'x': point.x, 'y': point.y})
        .toList(growable: false);
    final geometry = state.geometryControls;
    final enhancement = state.enhancementControls;
    final diagnostics = <String, Object?>{
      'resolution': '${source.width}x${source.height}',
      'sourcePath': source.path,
      'sourceWidth': source.width,
      'sourceHeight': source.height,
      'detectionTimeMs': state.detectionTimeMs,
      'ocrTimeMs': state.ocrTimeMs,
      'ocrConfidence': state.ocrConfidence,
      'documentConfidence': state.confidence,
      ...state.confidences.toJson(),
      'edgeThreshold': geometry.edgeThreshold,
      'cornerConfidenceWeight': geometry.cornerConfidence,
      'paperProbability': geometry.paperProbability,
      'aspectRatioWeight': geometry.aspectRatioWeight,
      'textEvidence': geometry.textEvidenceWeight,
      'backgroundPenalty': geometry.backgroundPenalty,
      'winningPolygon': corners,
      'candidateCount': state.candidates.length,
      'timestamp': now.toUtc().toIso8601String(),
      'perspectiveAngle': state.perspectiveAngle,
      'skewAngle': state.skewAngle,
      'cropRatio': state.cropRatio,
      'selectedFilter': state.selectedFilter.name,
      'edgeOverlayEnabled': state.showEdges,
      'documentMaskEnabled': state.showMask,
      'enhancementTimeMs': <String, double>{
        for (final entry in state.enhancementTimesMs.entries)
          entry.key.name: entry.value,
      },
      'ocrLanguages': state.ocrLanguages.toList(growable: false),
      'geometryControls': state.geometryControls.toArguments(),
      'enhancementControls': <String, double>{
        'magicPaperWhiten': enhancement.magicPaperWhiten,
        'magicAdaptiveContrast': enhancement.magicAdaptiveContrast,
        'magicBackgroundCleanup': enhancement.magicBackgroundCleanup,
        'magicSaturation': enhancement.magicSaturation,
        'ultraTextContrast': enhancement.ultraTextContrast,
        'ultraSharpening': enhancement.ultraSharpening,
        'ultraFadedTextRecovery': enhancement.ultraFadedTextRecovery,
        'ultraMicroContrast': enhancement.ultraMicroContrast,
        'ultraWhitening': enhancement.ultraWhitening,
        'ultraHaloSuppression': enhancement.ultraHaloSuppression,
      },
      'filterParameters': <String, Map<String, double>>{
        for (final filter in DeveloperLabFilter.values)
          filter.name: _enhancementParameters(
            enhancement.parametersFor(filter),
          ),
      },
      'geometryCandidates': state.candidates
          .map((candidate) => candidate.toJson())
          .toList(growable: false),
      'chosenCandidate': state.corners == null
          ? null
          : <String, Object?>{
              'corners': corners,
              'score': state.confidence,
              ...state.confidences.toJson(),
            },
      'artifactAvailability': <String, bool>{
        'edge': state.edgeBytes != null,
        'documentMask': state.maskBytes != null,
        'candidateContours': state.candidateContoursBytes != null,
        'winningPolygon': state.winningPolygonBytes != null,
        'perspective': state.perspectiveBytes != null,
        'white': state.filterPreviews.containsKey(DeveloperLabFilter.white),
        'magic': state.filterPreviews.containsKey(
          DeveloperLabFilter.magicColor,
        ),
        'ultra': state.filterPreviews.containsKey(DeveloperLabFilter.ultra),
        'grayscale': state.filterPreviews.containsKey(
          DeveloperLabFilter.grayscale,
        ),
        'photo': state.filterPreviews.containsKey(DeveloperLabFilter.photo),
      },
    };
    final directory = await _channel
        .invokeMethod<String>('exportDebugBundle', <String, Object>{
          'folderName': folderName,
          'ocrText': state.ocrText!,
          'diagnosticsJson': const JsonEncoder.withIndent(
            '  ',
          ).convert(diagnostics),
        });
    if (directory == null || directory.isEmpty) {
      throw const FormatException('Scanner Lab returned no export folder.');
    }
    return directory;
  }

  @override
  Future<void> clear() async {
    await _channel.invokeMethod<bool>('clear');
  }

  Map<String, double> _enhancementParameters(
    SessionEnhancementParameters parameters,
  ) {
    return <String, double>{
      'adaptiveContrast': parameters.adaptiveContrast,
      'adaptiveBrightness': parameters.adaptiveBrightness,
      'shadowRemoval': parameters.shadowRemoval,
      'highlightRecovery': parameters.highlightRecovery,
      'noiseReduction': parameters.noiseReduction,
      'backgroundWhitening': parameters.backgroundWhitening,
      'sharpening': parameters.sharpening,
      'colorSaturation': parameters.colorSaturation,
      'deskewDegrees': parameters.deskewDegrees,
    };
  }

  String _folderName(DateTime timestamp) {
    String two(int value) => value.toString().padLeft(2, '0');
    String three(int value) => value.toString().padLeft(3, '0');
    return '${timestamp.year}${two(timestamp.month)}${two(timestamp.day)}-'
        '${two(timestamp.hour)}${two(timestamp.minute)}${two(timestamp.second)}-'
        '${three(timestamp.millisecond)}';
  }

  Uint8List _bytes(Map<String, Object?>? result, String key) {
    final value = result?[key];
    if (value is Uint8List) return value;
    throw FormatException('Scanner Lab returned invalid $key bytes.');
  }

  String _string(Map<String, Object?>? result, String key) {
    final value = result?[key];
    if (value is String) return value;
    throw FormatException('Scanner Lab returned invalid $key.');
  }

  int _positiveInt(Map<String, Object?>? result, String key) {
    final value = result?[key];
    if (value is int && value > 0) return value;
    throw FormatException('Scanner Lab returned invalid $key.');
  }

  double _double(Object? value) {
    if (value is num) return value.toDouble();
    throw const FormatException('Scanner Lab returned an invalid number.');
  }
}
