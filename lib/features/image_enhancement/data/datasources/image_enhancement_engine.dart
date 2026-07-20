import 'package:patram/features/document_session/domain/entities/session_image.dart';
import 'package:patram/features/image_enhancement/domain/entities/image_enhancement_result.dart';

/// Low-level image processor isolated from repositories and presentation.
abstract interface class ImageEnhancementEngine {
  /// Renders one bounded preview.
  Future<ImageEnhancementPreview> renderPreview({
    required SessionImageReference source,
    required SessionEnhancementFilter filter,
    required SessionEnhancementParameters parameters,
    required int maximumDimension,
  });

  /// Renders one immutable full-resolution output.
  Future<ImageEnhancementOutput> renderOutput({
    required SessionImageReference source,
    required SessionEnhancementFilter filter,
    required SessionEnhancementParameters parameters,
  });

  /// Revokes the temporary deletion capability after a session commit.
  Future<void> commitOutput(SessionImageReference output);

  /// Discards only an uncommitted engine-owned output.
  Future<void> discardOutput(SessionImageReference output);
}
