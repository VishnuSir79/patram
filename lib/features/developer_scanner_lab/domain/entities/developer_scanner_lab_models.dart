import 'package:flutter/foundation.dart';
import 'package:patram/features/document_session/domain/entities/session_image.dart';
import 'package:patram/features/image_enhancement/domain/usecases/build_enhancement_parameters.dart';
import 'package:patram/features/scanner/domain/entities/document_geometry.dart';

enum DeveloperLabFilter {
  original('Original', SessionEnhancementFilter.original),
  auto('Auto', SessionEnhancementFilter.auto),
  magicColor('Magic Color', SessionEnhancementFilter.magicColor),
  ultra('Ultra', SessionEnhancementFilter.ultra),
  white('White', SessionEnhancementFilter.blackAndWhite),
  grayscale('Grayscale', SessionEnhancementFilter.grayscale),
  photo('Photo', SessionEnhancementFilter.photo);

  const DeveloperLabFilter(this.label, this.filter);

  final String label;
  final SessionEnhancementFilter filter;
}

@immutable
final class DeveloperGeometryControls {
  const DeveloperGeometryControls({
    this.edgeThreshold = 1,
    this.cornerConfidence = 0.08,
    this.paperProbability = 0.21,
    this.aspectRatioWeight = 0.05,
    this.textEvidenceWeight = 0.22,
    this.backgroundPenalty = 1,
  });

  final double edgeThreshold;
  final double cornerConfidence;
  final double paperProbability;
  final double aspectRatioWeight;
  final double textEvidenceWeight;
  final double backgroundPenalty;

  DeveloperGeometryControls copyWith({
    double? edgeThreshold,
    double? cornerConfidence,
    double? paperProbability,
    double? aspectRatioWeight,
    double? textEvidenceWeight,
    double? backgroundPenalty,
  }) {
    return DeveloperGeometryControls(
      edgeThreshold: edgeThreshold ?? this.edgeThreshold,
      cornerConfidence: cornerConfidence ?? this.cornerConfidence,
      paperProbability: paperProbability ?? this.paperProbability,
      aspectRatioWeight: aspectRatioWeight ?? this.aspectRatioWeight,
      textEvidenceWeight: textEvidenceWeight ?? this.textEvidenceWeight,
      backgroundPenalty: backgroundPenalty ?? this.backgroundPenalty,
    );
  }

  Map<String, double> toArguments() => <String, double>{
    'edgeThreshold': edgeThreshold,
    'cornerConfidence': cornerConfidence,
    'paperProbability': paperProbability,
    'aspectRatioWeight': aspectRatioWeight,
    'textEvidenceWeight': textEvidenceWeight,
    'backgroundPenalty': backgroundPenalty,
  };
}

@immutable
final class DeveloperEnhancementControls {
  const DeveloperEnhancementControls({
    this.magicPaperWhiten = 0.7,
    this.magicAdaptiveContrast = 0.68,
    this.magicBackgroundCleanup = 0.66,
    this.magicSaturation = 0.56,
    this.ultraTextContrast = 0.74,
    this.ultraSharpening = 0.55,
    this.ultraFadedTextRecovery = 0.62,
    this.ultraMicroContrast = 0.5,
    this.ultraWhitening = 0.76,
    this.ultraHaloSuppression = 0.42,
  });

  final double magicPaperWhiten;
  final double magicAdaptiveContrast;
  final double magicBackgroundCleanup;
  final double magicSaturation;
  final double ultraTextContrast;
  final double ultraSharpening;
  final double ultraFadedTextRecovery;
  final double ultraMicroContrast;
  final double ultraWhitening;
  final double ultraHaloSuppression;

  DeveloperEnhancementControls copyWith({
    double? magicPaperWhiten,
    double? magicAdaptiveContrast,
    double? magicBackgroundCleanup,
    double? magicSaturation,
    double? ultraTextContrast,
    double? ultraSharpening,
    double? ultraFadedTextRecovery,
    double? ultraMicroContrast,
    double? ultraWhitening,
    double? ultraHaloSuppression,
  }) {
    return DeveloperEnhancementControls(
      magicPaperWhiten: magicPaperWhiten ?? this.magicPaperWhiten,
      magicAdaptiveContrast:
          magicAdaptiveContrast ?? this.magicAdaptiveContrast,
      magicBackgroundCleanup:
          magicBackgroundCleanup ?? this.magicBackgroundCleanup,
      magicSaturation: magicSaturation ?? this.magicSaturation,
      ultraTextContrast: ultraTextContrast ?? this.ultraTextContrast,
      ultraSharpening: ultraSharpening ?? this.ultraSharpening,
      ultraFadedTextRecovery:
          ultraFadedTextRecovery ?? this.ultraFadedTextRecovery,
      ultraMicroContrast: ultraMicroContrast ?? this.ultraMicroContrast,
      ultraWhitening: ultraWhitening ?? this.ultraWhitening,
      ultraHaloSuppression: ultraHaloSuppression ?? this.ultraHaloSuppression,
    );
  }

  SessionEnhancementParameters parametersFor(DeveloperLabFilter filter) {
    final defaults = const BuildEnhancementParameters()(filter.filter);
    return switch (filter) {
      DeveloperLabFilter.magicColor => SessionEnhancementParameters(
        adaptiveContrast: magicAdaptiveContrast,
        adaptiveBrightness: defaults.adaptiveBrightness,
        shadowRemoval: magicBackgroundCleanup,
        highlightRecovery: defaults.highlightRecovery,
        noiseReduction: defaults.noiseReduction,
        backgroundWhitening: magicPaperWhiten,
        sharpening: defaults.sharpening,
        colorSaturation: magicSaturation,
      ),
      DeveloperLabFilter.ultra => SessionEnhancementParameters(
        adaptiveContrast: ultraTextContrast,
        adaptiveBrightness: ultraMicroContrast,
        shadowRemoval: defaults.shadowRemoval,
        highlightRecovery: ultraFadedTextRecovery,
        noiseReduction: ultraHaloSuppression,
        backgroundWhitening: ultraWhitening,
        sharpening: ultraSharpening,
        colorSaturation: defaults.colorSaturation,
      ),
      _ => defaults,
    };
  }
}

@immutable
final class DeveloperLabSource {
  const DeveloperLabSource({
    required this.path,
    required this.width,
    required this.height,
    required this.previewBytes,
  });

  final String path;
  final int width;
  final int height;
  final Uint8List previewBytes;
}

@immutable
final class DeveloperGeometryConfidences {
  const DeveloperGeometryConfidences({
    this.paperConfidence = 0,
    this.geometryConfidence = 0,
    this.cornerConfidence = 0,
    this.perspectiveConfidence = 0,
    this.edgeConfidence = 0,
    this.failureReasons = const <String>[],
    this.subject = 'noCandidate',
  });

  // Native measurements are percentages, independently computed per stage.
  final double paperConfidence;
  final double geometryConfidence;
  final double cornerConfidence;
  final double perspectiveConfidence;
  final double edgeConfidence;
  final List<String> failureReasons;
  final String subject;

  factory DeveloperGeometryConfidences.fromMap(Map<Object?, Object?> values) {
    double percentage(String key) {
      final value = values[key];
      if (value is! num || !value.isFinite || value < 0 || value > 100) {
        throw FormatException('Invalid geometry measurement: $key');
      }
      return value.toDouble();
    }

    final reasons = values['failureReasons'];
    if (reasons is! List<Object?> || reasons.any((value) => value is! String)) {
      throw const FormatException('Invalid geometry failure reasons');
    }
    return DeveloperGeometryConfidences(
      paperConfidence: percentage('paperConfidence'),
      geometryConfidence: percentage('geometryConfidence'),
      cornerConfidence: percentage('cornerConfidence'),
      perspectiveConfidence: percentage('perspectiveConfidence'),
      edgeConfidence: percentage('edgeConfidence'),
      failureReasons: List<String>.unmodifiable(reasons.cast<String>()),
      subject: values['confidenceSubject'] as String? ?? 'candidate',
    );
  }

  Map<String, Object> toJson() => <String, Object>{
    'paperConfidence': paperConfidence,
    'geometryConfidence': geometryConfidence,
    'cornerConfidence': cornerConfidence,
    'perspectiveConfidence': perspectiveConfidence,
    'edgeConfidence': edgeConfidence,
    'failureReasons': failureReasons,
    'confidenceSubject': subject,
  };
}

@immutable
final class DeveloperGeometryResult {
  const DeveloperGeometryResult({
    required this.corners,
    required this.confidence,
    required this.detectionTimeMs,
    required this.edgeBytes,
    required this.maskBytes,
    required this.perspectiveBytes,
    required this.illuminationBytes,
    required this.candidateContoursBytes,
    required this.winningPolygonBytes,
    required this.candidates,
    this.confidences = const DeveloperGeometryConfidences(),
  });

  final DocumentCorners? corners;
  final double confidence;
  final double detectionTimeMs;
  final Uint8List edgeBytes;
  final Uint8List maskBytes;
  final Uint8List? perspectiveBytes;
  final Uint8List illuminationBytes;
  final Uint8List candidateContoursBytes;
  final Uint8List winningPolygonBytes;
  final List<DeveloperGeometryCandidateDiagnostic> candidates;
  final DeveloperGeometryConfidences confidences;
}

@immutable
final class DeveloperGeometryCandidateDiagnostic {
  const DeveloperGeometryCandidateDiagnostic({
    required this.score,
    required this.textDensity,
    required this.paperProbability,
    required this.marginQuietness,
    required this.borderConfidence,
    required this.temporalStability,
    required this.edgeDensity,
    required this.rectangularity,
    required this.aspectRatioScore,
    required this.areaRatio,
    required this.fallback,
    required this.rejectionReason,
    this.confidences = const DeveloperGeometryConfidences(),
  });

  final double score;
  final double textDensity;
  final double paperProbability;
  final double marginQuietness;
  final double borderConfidence;
  final double temporalStability;
  final double edgeDensity;
  final double rectangularity;
  final double aspectRatioScore;
  final double areaRatio;
  final bool fallback;
  final String rejectionReason;
  final DeveloperGeometryConfidences confidences;

  Map<String, Object> toJson() => <String, Object>{
    ...confidences.toJson(),
    'score': score,
    'textDensity': textDensity,
    'paperProbability': paperProbability,
    'marginQuietness': marginQuietness,
    'borderConfidence': borderConfidence,
    'temporalStability': temporalStability,
    'edgeDensity': edgeDensity,
    'rectangularity': rectangularity,
    'aspectRatioScore': aspectRatioScore,
    'areaRatio': areaRatio,
    'fallback': fallback,
    'rejectionReason': rejectionReason,
  };
}

@immutable
final class DeveloperEnhancementResult {
  const DeveloperEnhancementResult({
    required this.bytes,
    required this.processingTimeMs,
    this.ocrInputBytes,
  });

  final Uint8List bytes;
  final double processingTimeMs;
  final Uint8List? ocrInputBytes;
}

@immutable
final class DeveloperOcrResult {
  const DeveloperOcrResult({
    required this.text,
    required this.confidence,
    required this.languages,
    required this.processingTimeMs,
  });

  final String text;
  final double? confidence;
  final Set<String> languages;
  final double processingTimeMs;
}
