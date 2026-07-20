import 'package:patram/features/document_session/domain/entities/session_image.dart';
import 'package:patram/features/image_enhancement/domain/entities/image_enhancement_result.dart';
import 'package:patram/features/image_enhancement/domain/repositories/image_enhancement_repository.dart';

/// Renders a transient, bounded representation of one filter selection.
final class RenderEnhancementPreview {
  /// Creates the use case.
  const RenderEnhancementPreview(this._repository);

  final ImageEnhancementRepository _repository;

  /// Processes only the currently active page source.
  Future<ImageEnhancementPreview> call({
    required SessionImageReference source,
    required SessionEnhancementFilter filter,
    required SessionEnhancementParameters parameters,
    required int maximumDimension,
  }) {
    return _repository.renderPreview(
      source: source,
      filter: filter,
      parameters: parameters,
      maximumDimension: maximumDimension,
    );
  }
}
