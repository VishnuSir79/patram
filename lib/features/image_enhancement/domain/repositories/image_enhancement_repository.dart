import 'package:patram/features/document_session/domain/entities/session_image.dart';
import 'package:patram/features/image_enhancement/domain/entities/image_enhancement_result.dart';

/// Non-destructive enhancement boundary owned by the domain layer.
abstract interface class ImageEnhancementRepository {
  /// Renders a bounded transient preview for the active page only.
  Future<ImageEnhancementPreview> renderPreview({
    required SessionImageReference source,
    required SessionEnhancementFilter filter,
    required SessionEnhancementParameters parameters,
    required int maximumDimension,
  });

  /// Creates a new full-resolution derivative without changing [source].
  Future<ImageEnhancementOutput> renderOutput({
    required SessionImageReference source,
    required SessionEnhancementFilter filter,
    required SessionEnhancementParameters parameters,
  });

  /// Finalizes an output after its metadata is committed to session state.
  Future<void> commitOutput(SessionImageReference output);

  /// Removes an uncommitted derivative after an atomic batch failure.
  Future<void> discardOutput(SessionImageReference output);

  /// Drops bounded transient preview data.
  void clearPreviewCache();
}
