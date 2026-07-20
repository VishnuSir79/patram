import 'package:patram/features/scanner/domain/entities/document_geometry.dart';

/// Output from a perspective-correction engine.
final class CropEngineResult {
  /// Creates a flattened local image result.
  const CropEngineResult({required this.uri, required this.imageSize});

  /// URI of the generated image.
  final Uri uri;

  /// Flattened image dimensions.
  final DocumentImageSize imageSize;
}

/// Low-level replaceable perspective-correction engine.
abstract interface class DocumentCropEngine {
  /// Rotates, warps, and encodes one original page.
  Future<CropEngineResult> correct({
    required Uri originalUri,
    required DocumentCorners corners,
    required int quarterTurns,
  });

  /// Deletes one engine-owned staging file when present.
  Future<void> discard(Uri uri);
}
