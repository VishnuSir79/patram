import 'package:patram/features/document_session/domain/entities/session_image.dart';

/// Input required to create or replace a session page.
final class NewSessionPage {
  /// Creates a page input with immutable source and derivative references.
  const NewSessionPage({
    required this.originalImage,
    required this.processedImage,
    required this.cropMetadata,
    this.enhancementMetadata = SessionEnhancementMetadata.original,
    this.rotationMetadata = SessionRotationMetadata.none,
  }) : assert(
         (processedImage == null && cropMetadata == null) ||
             (processedImage != null && cropMetadata != null),
       );

  /// Untouched capture retained as the source of truth.
  final SessionImageReference originalImage;

  /// Flattened crop derivative, when crop has been applied.
  final SessionImageReference? processedImage;

  /// Crop provenance associated with [processedImage].
  final SessionCropMetadata? cropMetadata;

  /// Optional enhancement provenance.
  final SessionEnhancementMetadata enhancementMetadata;

  /// Reversible display rotation.
  final SessionRotationMetadata rotationMetadata;
}

/// One page and its non-destructive image-processing pipeline.
final class SessionPage {
  /// Creates a session page.
  const SessionPage({
    required this.pageId,
    required this.originalImage,
    required this.processedImage,
    required this.cropMetadata,
    required this.enhancementMetadata,
    required this.rotationMetadata,
  });

  /// Stable page identity within and across reorder operations.
  final String pageId;

  /// Untouched source image. It is never overwritten by session operations.
  final SessionImageReference originalImage;

  /// Perspective-corrected derivative, when available.
  final SessionImageReference? processedImage;

  /// Crop provenance associated with [processedImage].
  final SessionCropMetadata? cropMetadata;

  /// Enhancement provenance and optional derivative.
  final SessionEnhancementMetadata enhancementMetadata;

  /// Reversible rotation applied after other image stages.
  final SessionRotationMetadata rotationMetadata;

  /// Image decoded for the current page preview before display rotation.
  SessionImageReference get currentPreviewImage {
    return enhancementMetadata.outputImage ?? processedImage ?? originalImage;
  }

  /// Immutable input to the enhancement stage after crop, when available.
  SessionImageReference get enhancementSourceImage {
    return processedImage ?? originalImage;
  }

  /// Creates a page from validated input and generated identity.
  factory SessionPage.fromInput({
    required String pageId,
    required NewSessionPage input,
  }) {
    return SessionPage(
      pageId: pageId,
      originalImage: input.originalImage,
      processedImage: input.processedImage,
      cropMetadata: input.cropMetadata,
      enhancementMetadata: input.enhancementMetadata,
      rotationMetadata: input.rotationMetadata,
    );
  }

  /// Creates an independent page identity that shares immutable image assets.
  SessionPage duplicate(String duplicatePageId) {
    return SessionPage(
      pageId: duplicatePageId,
      originalImage: originalImage,
      processedImage: processedImage,
      cropMetadata: cropMetadata,
      enhancementMetadata: enhancementMetadata,
      rotationMetadata: rotationMetadata,
    );
  }

  /// Replaces page content while retaining this page's position and identity.
  SessionPage replaceWith(NewSessionPage input) {
    return SessionPage.fromInput(pageId: pageId, input: input);
  }

  /// Returns the page rotated counter-clockwise.
  SessionPage rotateLeft() => _withRotation(rotationMetadata.rotateLeft());

  /// Returns the page rotated clockwise.
  SessionPage rotateRight() => _withRotation(rotationMetadata.rotateRight());

  /// Restores the untouched source without deleting any immutable derivative.
  SessionPage restoreOriginal() {
    return SessionPage(
      pageId: pageId,
      originalImage: originalImage,
      processedImage: null,
      cropMetadata: null,
      enhancementMetadata: SessionEnhancementMetadata.original,
      rotationMetadata: SessionRotationMetadata.none,
    );
  }

  /// Approves enhancement metadata without changing any earlier pipeline stage.
  SessionPage withEnhancement(SessionEnhancementMetadata enhancement) {
    return SessionPage(
      pageId: pageId,
      originalImage: originalImage,
      processedImage: processedImage,
      cropMetadata: cropMetadata,
      enhancementMetadata: enhancement,
      rotationMetadata: rotationMetadata,
    );
  }

  SessionPage _withRotation(SessionRotationMetadata rotation) {
    return SessionPage(
      pageId: pageId,
      originalImage: originalImage,
      processedImage: processedImage,
      cropMetadata: cropMetadata,
      enhancementMetadata: enhancementMetadata,
      rotationMetadata: rotation,
    );
  }
}
