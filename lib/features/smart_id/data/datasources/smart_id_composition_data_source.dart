/// One file-backed image input to the low-level compositor.
final class SmartIdCompositionInputData {
  /// Creates an input record.
  const SmartIdCompositionInputData({
    required this.path,
    required this.quarterTurns,
    required this.leftMillimeters,
    required this.topMillimeters,
    required this.widthMillimeters,
    required this.heightMillimeters,
  });

  /// App-private source path.
  final String path;

  /// Clockwise source rotation.
  final int quarterTurns;

  /// A4 placement left coordinate.
  final double leftMillimeters;

  /// A4 placement top coordinate.
  final double topMillimeters;

  /// Correct-ratio placement width.
  final double widthMillimeters;

  /// Correct-ratio placement height.
  final double heightMillimeters;
}

/// Complete primitive request safe to copy into an isolate.
final class SmartIdCompositionDataRequest {
  /// Creates a composition request.
  SmartIdCompositionDataRequest({
    required this.outputPath,
    required List<SmartIdCompositionInputData> inputs,
  }) : inputs = List.unmodifiable(inputs);

  /// Feature-owned destination path.
  final String outputPath;

  /// Front-then-back placement inputs.
  final List<SmartIdCompositionInputData> inputs;
}

/// Low-level generated raster metadata.
final class SmartIdCompositionDataResult {
  /// Creates a result.
  const SmartIdCompositionDataResult({
    required this.path,
    required this.width,
    required this.height,
  });

  /// Generated file path.
  final String path;

  /// Encoded pixel width.
  final int width;

  /// Encoded pixel height.
  final int height;
}

/// Background A4 composition engine boundary.
abstract interface class SmartIdCompositionDataSource {
  /// Composes inputs while maintaining aspect ratio and placement.
  Future<SmartIdCompositionDataResult> compose(
    SmartIdCompositionDataRequest request,
  );

  /// Removes only the specified feature-owned composition.
  Future<void> discard(String path);
}
