import 'package:patram/features/document_session/domain/entities/session_image.dart';
import 'package:patram/features/document_session/domain/entities/session_page.dart';
import 'package:patram/features/image_enhancement/domain/repositories/image_enhancement_repository.dart';

/// Creates one approved enhancement metadata record and immutable derivative.
final class ApplyImageEnhancement {
  /// Creates the use case.
  const ApplyImageEnhancement(this._repository);

  /// Version of the deterministic native processing contract.
  static const processorVersion = 'patram-opencv-9';

  final ImageEnhancementRepository _repository;

  /// Applies [filter] to the page's post-crop source without overwriting it.
  Future<SessionEnhancementMetadata> call({
    required SessionPage page,
    required SessionEnhancementFilter filter,
    required SessionEnhancementParameters parameters,
  }) async {
    if (filter == SessionEnhancementFilter.original) {
      return SessionEnhancementMetadata.original;
    }
    final result = await _repository.renderOutput(
      source: page.enhancementSourceImage,
      filter: filter,
      parameters: parameters,
    );
    return SessionEnhancementMetadata(
      filter: filter,
      parameters: parameters,
      outputImage: result.image,
      processorVersion: processorVersion,
    );
  }
}
