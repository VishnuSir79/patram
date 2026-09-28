/// Stable reference to an immutable, app-private page image.
final class SessionImageReference {
  /// Creates an image reference with its oriented pixel dimensions.
  const SessionImageReference({
    required this.uri,
    required this.width,
    required this.height,
  }) : assert(width > 0),
       assert(height > 0);

  /// App-private file URI.
  final Uri uri;

  /// Oriented pixel width.
  final int width;

  /// Oriented pixel height.
  final int height;

  /// Width-to-height ratio before session rotation metadata is applied.
  double get aspectRatio => width / height;

  @override
  bool operator ==(Object other) {
    return other is SessionImageReference &&
        other.uri == uri &&
        other.width == width &&
        other.height == height;
  }

  @override
  int get hashCode => Object.hash(uri, width, height);
}

/// A normalized crop coordinate independent of source resolution.
final class SessionCropPoint {
  /// Creates a normalized point.
  const SessionCropPoint({required this.x, required this.y})
    : assert(x >= 0 && x <= 1),
      assert(y >= 0 && y <= 1);

  /// Horizontal position from the image's left edge.
  final double x;

  /// Vertical position from the image's top edge.
  final double y;

  @override
  bool operator ==(Object other) {
    return other is SessionCropPoint && other.x == x && other.y == y;
  }

  @override
  int get hashCode => Object.hash(x, y);
}

/// Provenance for the non-destructive crop stage.
final class SessionCropMetadata {
  /// Creates crop metadata in clockwise corner order.
  SessionCropMetadata({
    required List<SessionCropPoint> corners,
    required this.sourceQuarterTurns,
  }) : assert(corners.length == 4),
       assert(sourceQuarterTurns >= 0 && sourceQuarterTurns < 4),
       corners = List.unmodifiable(corners);

  /// Top-left, top-right, bottom-right, and bottom-left coordinates.
  final List<SessionCropPoint> corners;

  /// Rotation applied before perspective correction.
  final int sourceQuarterTurns;

  @override
  bool operator ==(Object other) {
    if (other is! SessionCropMetadata ||
        other.sourceQuarterTurns != sourceQuarterTurns ||
        other.corners.length != corners.length) {
      return false;
    }
    for (var index = 0; index < corners.length; index += 1) {
      if (other.corners[index] != corners[index]) {
        return false;
      }
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll([sourceQuarterTurns, ...corners]);
}

/// Stable, user-facing enhancement treatments.
enum SessionEnhancementFilter {
  original,
  auto,
  magicColor,
  color,
  blackAndWhite,
  grayscale,
  photo,
  ultra,
}

/// Algorithm inputs retained independently from immutable image derivatives.
final class SessionEnhancementParameters {
  /// Creates normalized enhancement inputs.
  const SessionEnhancementParameters({
    required this.adaptiveContrast,
    required this.adaptiveBrightness,
    required this.shadowRemoval,
    required this.highlightRecovery,
    required this.noiseReduction,
    required this.backgroundWhitening,
    required this.sharpening,
    required this.colorSaturation,
    this.deskewDegrees = 0,
  }) : assert(adaptiveContrast >= 0 && adaptiveContrast <= 1),
       assert(adaptiveBrightness >= 0 && adaptiveBrightness <= 1),
       assert(shadowRemoval >= 0 && shadowRemoval <= 1),
       assert(highlightRecovery >= 0 && highlightRecovery <= 1),
       assert(noiseReduction >= 0 && noiseReduction <= 1),
       assert(backgroundWhitening >= 0 && backgroundWhitening <= 1),
       assert(sharpening >= 0 && sharpening <= 1),
       assert(colorSaturation >= 0 && colorSaturation <= 1),
       assert(deskewDegrees >= -15 && deskewDegrees <= 15);

  /// Local contrast recovery strength from zero to one.
  final double adaptiveContrast;

  /// Content-aware brightness correction strength from zero to one.
  final double adaptiveBrightness;

  /// Uneven shadow suppression strength from zero to one.
  final double shadowRemoval;

  /// Bright-detail recovery strength from zero to one.
  final double highlightRecovery;

  /// Noise reduction strength from zero to one.
  final double noiseReduction;

  /// Paper background normalization strength from zero to one.
  final double backgroundWhitening;

  /// Edge sharpening strength from zero to one.
  final double sharpening;

  /// Color saturation strength from zero to one.
  final double colorSaturation;

  /// Reserved manual deskew input. Automatic estimation remains a later hook.
  final double deskewDegrees;

  /// Parameters that perform no visual enhancement.
  static const original = SessionEnhancementParameters(
    adaptiveContrast: 0,
    adaptiveBrightness: 0,
    shadowRemoval: 0,
    highlightRecovery: 0,
    noiseReduction: 0,
    backgroundWhitening: 0,
    sharpening: 0,
    colorSaturation: 0,
  );

  @override
  bool operator ==(Object other) {
    return other is SessionEnhancementParameters &&
        other.adaptiveContrast == adaptiveContrast &&
        other.adaptiveBrightness == adaptiveBrightness &&
        other.shadowRemoval == shadowRemoval &&
        other.highlightRecovery == highlightRecovery &&
        other.noiseReduction == noiseReduction &&
        other.backgroundWhitening == backgroundWhitening &&
        other.sharpening == sharpening &&
        other.colorSaturation == colorSaturation &&
        other.deskewDegrees == deskewDegrees;
  }

  @override
  int get hashCode => Object.hash(
    adaptiveContrast,
    adaptiveBrightness,
    shadowRemoval,
    highlightRecovery,
    noiseReduction,
    backgroundWhitening,
    sharpening,
    colorSaturation,
    deskewDegrees,
  );
}

/// Provenance for one approved, non-destructive enhancement derivative.
final class SessionEnhancementMetadata {
  /// Creates enhancement metadata separately from source and crop metadata.
  const SessionEnhancementMetadata({
    required this.filter,
    required this.parameters,
    required this.outputImage,
    required this.processorVersion,
  }) : assert(
         filter == SessionEnhancementFilter.original
             ? outputImage == null
             : outputImage != null,
       );

  /// Approved filter identity.
  final SessionEnhancementFilter filter;

  /// Exact normalized algorithm inputs used to create [outputImage].
  final SessionEnhancementParameters parameters;

  /// Immutable enhancement output, or null for the original treatment.
  final SessionImageReference? outputImage;

  /// Stable processing recipe version for reproducibility and migration.
  final String processorVersion;

  /// Metadata for an unenhanced page.
  static const original = SessionEnhancementMetadata(
    filter: SessionEnhancementFilter.original,
    parameters: SessionEnhancementParameters.original,
    outputImage: null,
    processorVersion: 'original',
  );

  @override
  bool operator ==(Object other) {
    return other is SessionEnhancementMetadata &&
        other.filter == filter &&
        other.parameters == parameters &&
        other.outputImage == outputImage &&
        other.processorVersion == processorVersion;
  }

  @override
  int get hashCode =>
      Object.hash(filter, parameters, outputImage, processorVersion);
}

/// Reversible clockwise display rotation in 90-degree steps.
final class SessionRotationMetadata {
  /// Creates normalized rotation metadata.
  const SessionRotationMetadata({required this.quarterTurns})
    : assert(quarterTurns >= 0 && quarterTurns < 4);

  /// Clockwise quarter turns applied after crop and enhancement.
  final int quarterTurns;

  /// Unrotated metadata.
  static const none = SessionRotationMetadata(quarterTurns: 0);

  /// Returns one clockwise rotation.
  SessionRotationMetadata rotateRight() {
    return SessionRotationMetadata(quarterTurns: (quarterTurns + 1) % 4);
  }

  /// Returns one counter-clockwise rotation.
  SessionRotationMetadata rotateLeft() {
    return SessionRotationMetadata(quarterTurns: (quarterTurns + 3) % 4);
  }

  @override
  bool operator ==(Object other) {
    return other is SessionRotationMetadata &&
        other.quarterTurns == quarterTurns;
  }

  @override
  int get hashCode => quarterTurns.hashCode;
}
