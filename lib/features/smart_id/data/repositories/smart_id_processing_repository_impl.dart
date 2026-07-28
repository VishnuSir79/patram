import 'dart:typed_data';

import 'package:patram/features/document_session/domain/entities/session_image.dart';
import 'package:patram/features/document_session/domain/entities/session_page.dart';
import 'package:patram/features/document_session/domain/repositories/session_image_repository.dart';
import 'package:patram/features/image_enhancement/domain/repositories/image_enhancement_repository.dart';
import 'package:patram/features/image_enhancement/domain/usecases/apply_image_enhancement.dart';
import 'package:patram/features/image_enhancement/domain/usecases/build_enhancement_parameters.dart';
import 'package:patram/features/image_enhancement/domain/usecases/render_enhancement_preview.dart';
import 'package:patram/features/scanner/domain/entities/captured_page.dart';
import 'package:patram/features/scanner/domain/entities/document_geometry.dart';
import 'package:patram/features/scanner/domain/repositories/document_crop_repository.dart';
import 'package:patram/features/smart_id/domain/entities/smart_id_document.dart';
import 'package:patram/features/smart_id/domain/entities/smart_id_failure.dart';
import 'package:patram/features/smart_id/domain/repositories/smart_id_processing_repository.dart';

/// Adapts existing crop, preview, and enhancement ports for Smart ID use.
final class SmartIdProcessingRepositoryImpl
    implements SmartIdProcessingRepository {
  /// Creates the adapter.
  const SmartIdProcessingRepositoryImpl(
    this._cropRepository,
    this._imageRepository,
    this._enhancementRepository,
  );

  final DocumentCropRepository _cropRepository;
  final SessionImageRepository _imageRepository;
  final ImageEnhancementRepository _enhancementRepository;

  @override
  Future<Uint8List> loadOriginalPreview(SmartIdSideCapture capture) async {
    try {
      return await _imageRepository.load(
        capture.page.originalImage,
        SessionImageVariant.preview,
      );
    } on Object {
      throw const SmartIdFailure(
        kind: SmartIdFailureKind.imageUnavailable,
        code: 'smart_id_original_preview_unavailable',
      );
    }
  }

  @override
  Future<SmartIdSideCapture> recrop({
    required SmartIdSideCapture capture,
    required DocumentCorners corners,
    required int quarterTurns,
  }) async {
    try {
      final result = await _cropRepository.correctPerspective(
        original: CapturedPage(
          uri: capture.page.originalImage.uri,
          source: CapturedPageSource.camera,
          createdAt: DateTime.now().toUtc(),
        ),
        corners: corners,
        quarterTurns: quarterTurns,
      );
      final replacement = capture.copyWith(
        page: SessionPage(
          pageId: capture.page.pageId,
          originalImage: capture.page.originalImage,
          processedImage: SessionImageReference(
            uri: result.uri,
            width: result.imageSize.width,
            height: result.imageSize.height,
          ),
          cropMetadata: SessionCropMetadata(
            corners: corners.points
                .map((point) => SessionCropPoint(x: point.x, y: point.y))
                .toList(growable: false),
            sourceQuarterTurns: quarterTurns,
          ),
          enhancementMetadata: SessionEnhancementMetadata.original,
          rotationMetadata: SessionRotationMetadata.none,
        ),
      );
      final previousProcessed = capture.page.processedImage;
      if (previousProcessed != null &&
          previousProcessed.uri != result.uri &&
          previousProcessed.uri != capture.page.originalImage.uri) {
        await _cropRepository.discardAsset(previousProcessed.uri);
      }
      final previousEnhancement = capture.page.enhancementMetadata.outputImage;
      if (previousEnhancement != null &&
          previousEnhancement.uri != result.uri &&
          previousEnhancement.uri != previousProcessed?.uri) {
        await _cropRepository.discardAsset(previousEnhancement.uri);
      }
      return replacement;
    } on SmartIdFailure {
      rethrow;
    } on Object {
      throw const SmartIdFailure(
        kind: SmartIdFailureKind.cropFailed,
        code: 'smart_id_recrop_failed',
      );
    }
  }

  @override
  Future<Uint8List> renderEnhancementPreview({
    required SmartIdSideCapture capture,
    required SessionEnhancementFilter filter,
  }) async {
    if (filter == SessionEnhancementFilter.original) {
      try {
        return await _imageRepository.load(
          capture.page.enhancementSourceImage,
          SessionImageVariant.preview,
        );
      } on Object {
        throw const SmartIdFailure(
          kind: SmartIdFailureKind.imageUnavailable,
          code: 'smart_id_enhancement_source_unavailable',
        );
      }
    }
    try {
      final parameters = const BuildEnhancementParameters()(filter);
      final preview = await RenderEnhancementPreview(_enhancementRepository)(
        source: capture.page.enhancementSourceImage,
        filter: filter,
        parameters: parameters,
        maximumDimension: 1600,
      );
      return preview.bytes;
    } on Object {
      throw const SmartIdFailure(
        kind: SmartIdFailureKind.enhancementFailed,
        code: 'smart_id_enhancement_preview_failed',
      );
    }
  }

  @override
  Future<SmartIdSideCapture> applyEnhancement({
    required SmartIdSideCapture capture,
    required SessionEnhancementFilter filter,
  }) async {
    SessionImageReference? newOutput;
    try {
      final parameters = const BuildEnhancementParameters()(filter);
      final metadata = await ApplyImageEnhancement(_enhancementRepository)(
        page: capture.page,
        filter: filter,
        parameters: parameters,
      );
      final output = metadata.outputImage;
      newOutput = output;
      if (output != null) {
        await _enhancementRepository.commitOutput(output);
      }
      final replacement = capture.copyWith(
        page: capture.page.withEnhancement(metadata),
      );
      final previousOutput = capture.page.enhancementMetadata.outputImage;
      if (previousOutput != null && previousOutput.uri != output?.uri) {
        await _cropRepository.discardAsset(previousOutput.uri);
      }
      return replacement;
    } on Object {
      if (newOutput != null) {
        try {
          await _enhancementRepository.discardOutput(newOutput);
        } on Object {
          // Preserve the primary enhancement failure.
        }
      }
      throw const SmartIdFailure(
        kind: SmartIdFailureKind.enhancementFailed,
        code: 'smart_id_enhancement_apply_failed',
      );
    }
  }

  @override
  Future<void> releaseCapture(SmartIdSideCapture capture) async {
    final uris = <Uri>{
      capture.page.originalImage.uri,
      if (capture.page.processedImage case final image?) image.uri,
      if (capture.page.enhancementMetadata.outputImage case final image?)
        image.uri,
    };
    try {
      for (final uri in uris) {
        await _cropRepository.discardAsset(uri);
      }
    } on Object {
      throw const SmartIdFailure(
        kind: SmartIdFailureKind.storageFailed,
        code: 'smart_id_replaced_capture_cleanup_failed',
      );
    }
  }
}
