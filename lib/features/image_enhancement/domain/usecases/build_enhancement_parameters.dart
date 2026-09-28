import 'package:patram/features/document_session/domain/entities/session_image.dart';

/// Maps stable filter identities to versioned, deterministic processing inputs.
final class BuildEnhancementParameters {
  /// Creates the use case.
  const BuildEnhancementParameters();

  /// Returns the normalized recipe for [filter].
  SessionEnhancementParameters call(SessionEnhancementFilter filter) {
    return switch (filter) {
      SessionEnhancementFilter.original =>
        SessionEnhancementParameters.original,
      SessionEnhancementFilter.auto => _auto,
      SessionEnhancementFilter.magicColor => _magicColor,
      SessionEnhancementFilter.color => _color,
      SessionEnhancementFilter.blackAndWhite => _blackAndWhite,
      SessionEnhancementFilter.grayscale => _grayscale,
      SessionEnhancementFilter.photo => _photo,
      SessionEnhancementFilter.ultra => _ultra,
    };
  }

  static const _auto = SessionEnhancementParameters(
    adaptiveContrast: 0.65,
    adaptiveBrightness: 0.45,
    shadowRemoval: 0.5,
    highlightRecovery: 0.35,
    noiseReduction: 0.35,
    backgroundWhitening: 0.45,
    sharpening: 0.4,
    colorSaturation: 0.35,
  );
  static const _magicColor = SessionEnhancementParameters(
    adaptiveContrast: 0.68,
    adaptiveBrightness: 0.44,
    shadowRemoval: 0.66,
    highlightRecovery: 0.5,
    noiseReduction: 0.34,
    backgroundWhitening: 0.7,
    sharpening: 0.42,
    colorSaturation: 0.56,
  );
  static const _color = SessionEnhancementParameters(
    adaptiveContrast: 0.45,
    adaptiveBrightness: 0.25,
    shadowRemoval: 0.25,
    highlightRecovery: 0.25,
    noiseReduction: 0.2,
    backgroundWhitening: 0.15,
    sharpening: 0.3,
    colorSaturation: 0.55,
  );
  static const _blackAndWhite = SessionEnhancementParameters(
    adaptiveContrast: 0.9,
    adaptiveBrightness: 0.55,
    shadowRemoval: 0.65,
    highlightRecovery: 0.35,
    noiseReduction: 0.4,
    backgroundWhitening: 0.85,
    sharpening: 0.65,
    colorSaturation: 0,
  );
  static const _grayscale = SessionEnhancementParameters(
    adaptiveContrast: 0.7,
    adaptiveBrightness: 0.4,
    shadowRemoval: 0.45,
    highlightRecovery: 0.35,
    noiseReduction: 0.35,
    backgroundWhitening: 0.5,
    sharpening: 0.45,
    colorSaturation: 0,
  );
  static const _photo = SessionEnhancementParameters(
    adaptiveContrast: 0.3,
    adaptiveBrightness: 0.15,
    shadowRemoval: 0.15,
    highlightRecovery: 0.4,
    noiseReduction: 0.4,
    backgroundWhitening: 0,
    sharpening: 0.25,
    colorSaturation: 0.5,
  );
  static const _ultra = SessionEnhancementParameters(
    adaptiveContrast: 0.74,
    adaptiveBrightness: 0.5,
    shadowRemoval: 0.74,
    highlightRecovery: 0.62,
    noiseReduction: 0.42,
    backgroundWhitening: 0.76,
    sharpening: 0.55,
    colorSaturation: 0.43,
  );
}
