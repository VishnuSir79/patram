import 'package:patram/features/scanner/domain/entities/captured_page.dart';
import 'package:patram/features/scanner/domain/entities/document_geometry.dart';
import 'package:patram/features/scanner/domain/entities/prepared_page.dart';
import 'package:patram/features/scanner/domain/repositories/document_crop_repository.dart';
import 'package:patram/features/scanner/domain/repositories/document_detection_repository.dart';

/// Creates an automatic crop while retaining the original for manual review.
final class CreateCropReview {
  /// Creates the use case from replaceable processing boundaries.
  const CreateCropReview(this._detectionRepository);

  final DocumentDetectionRepository _detectionRepository;

  /// Detects a reviewable proposal without blocking on a full-resolution warp.
  Future<CropReviewDraft> call(CapturedPage original) async {
    final analysis = await _detectionRepository.detectCapturedDocument(
      original,
    );
    final corners =
        analysis.detection.corners ?? const DocumentCorners.fallback();
    final automaticCrop = PreparedPage(
      uri: original.uri,
      source: original.source,
      createdAt: original.createdAt,
      imageSize: analysis.imageSize,
    );
    return CropReviewDraft(
      original: original,
      analysis: analysis,
      corners: corners,
      automaticCrop: automaticCrop,
      quarterTurns: 0,
      wasManuallyAdjusted: false,
    );
  }
}

/// Commits the reviewed crop and retires obsolete staging assets.
final class ConfirmCropReview {
  /// Creates the use case.
  const ConfirmCropReview(this._cropRepository);

  final DocumentCropRepository _cropRepository;

  /// Produces a final derivative while preserving its immutable source.
  Future<PreparedPage> call(CropReviewDraft draft) async {
    if (!draft.canConfirm) {
      throw StateError('Crop corners must form a valid document.');
    }

    final needsFullResolutionCorrection =
        draft.wasManuallyAdjusted ||
        draft.automaticCrop.uri == draft.original.uri;
    final result = needsFullResolutionCorrection
        ? await _cropRepository.correctPerspective(
            original: draft.original,
            corners: draft.corners,
            quarterTurns: draft.quarterTurns,
          )
        : draft.automaticCrop;

    if (result.uri != draft.automaticCrop.uri &&
        draft.automaticCrop.uri != draft.original.uri) {
      await _cropRepository.discardAsset(draft.automaticCrop.uri);
    }
    return result.withSourceProvenance(
      originalUri: draft.original.uri,
      originalImageSize: draft.analysis.imageSize,
      cropCorners: draft.corners,
      cropQuarterTurns: draft.quarterTurns,
    );
  }
}

/// Discards an unconfirmed capture and every derived staging image.
final class DiscardCropReview {
  /// Creates the use case.
  const DiscardCropReview(this._cropRepository);

  final DocumentCropRepository _cropRepository;

  /// Removes the original and automatic crop.
  Future<void> call(CropReviewDraft draft) async {
    if (draft.automaticCrop.uri != draft.original.uri) {
      await _cropRepository.discardAsset(draft.automaticCrop.uri);
    }
    await _cropRepository.discardAsset(draft.original.uri);
  }
}

/// Discards a scanner-owned staging asset before a crop draft exists.
final class DiscardScannerAsset {
  /// Creates the use case.
  const DiscardScannerAsset(this._cropRepository);

  final DocumentCropRepository _cropRepository;

  /// Removes the asset at [uri].
  Future<void> call(Uri uri) => _cropRepository.discardAsset(uri);
}
