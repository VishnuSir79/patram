import 'dart:typed_data';

import 'package:patram/features/document_session/domain/entities/session_image.dart';
import 'package:patram/features/scanner/domain/entities/document_geometry.dart';
import 'package:patram/features/smart_id/domain/entities/smart_id_document.dart';

/// Reused crop and enhancement operations required by Smart ID orchestration.
abstract interface class SmartIdProcessingRepository {
  /// Loads a bounded original-image preview for manual recrop.
  Future<Uint8List> loadOriginalPreview(SmartIdSideCapture capture);

  /// Creates a new perspective-corrected derivative from the retained original.
  Future<SmartIdSideCapture> recrop({
    required SmartIdSideCapture capture,
    required DocumentCorners corners,
    required int quarterTurns,
  });

  /// Renders a bounded preview through the existing enhancement engine.
  Future<Uint8List> renderEnhancementPreview({
    required SmartIdSideCapture capture,
    required SessionEnhancementFilter filter,
  });

  /// Creates and commits an enhancement derivative without changing crop data.
  Future<SmartIdSideCapture> applyEnhancement({
    required SmartIdSideCapture capture,
    required SessionEnhancementFilter filter,
  });

  /// Releases a replaced scanner-owned capture after a new side is committed.
  Future<void> releaseCapture(SmartIdSideCapture capture);
}
