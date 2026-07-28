import 'dart:typed_data';

import 'package:patram/features/document_session/domain/entities/session_image.dart';
import 'package:patram/features/scanner/domain/entities/document_geometry.dart';
import 'package:patram/features/smart_id/domain/entities/smart_id_document.dart';
import 'package:patram/features/smart_id/domain/repositories/smart_id_processing_repository.dart';

/// Loads a bounded original preview before manual recrop.
final class LoadSmartIdRecropPreview {
  /// Creates the use case.
  const LoadSmartIdRecropPreview(this._repository);

  final SmartIdProcessingRepository _repository;

  /// Loads preview bytes without decoding the full source in Dart UI memory.
  Future<Uint8List> call(SmartIdSideCapture capture) {
    return _repository.loadOriginalPreview(capture);
  }
}

/// Reapplies perspective correction to the retained original.
final class RecropSmartIdSide {
  /// Creates the use case.
  const RecropSmartIdSide(this._repository);

  final SmartIdProcessingRepository _repository;

  /// Produces a replacement crop derivative.
  Future<SmartIdSideCapture> call({
    required SmartIdSideCapture capture,
    required DocumentCorners corners,
    required int quarterTurns,
  }) {
    if (!corners.isValid || quarterTurns < 0 || quarterTurns > 3) {
      throw StateError('A valid crop and rotation are required.');
    }
    return _repository.recrop(
      capture: capture,
      corners: corners,
      quarterTurns: quarterTurns,
    );
  }
}

/// Renders one bounded enhancement preview through the existing engine.
final class PreviewSmartIdEnhancement {
  /// Creates the use case.
  const PreviewSmartIdEnhancement(this._repository);

  final SmartIdProcessingRepository _repository;

  /// Renders a filter preview for only the selected side.
  Future<Uint8List> call({
    required SmartIdSideCapture capture,
    required SessionEnhancementFilter filter,
  }) {
    return _repository.renderEnhancementPreview(
      capture: capture,
      filter: filter,
    );
  }
}

/// Commits one non-destructive enhancement derivative.
final class EnhanceSmartIdSide {
  /// Creates the use case.
  const EnhanceSmartIdSide(this._repository);

  final SmartIdProcessingRepository _repository;

  /// Applies [filter] without changing the source or crop.
  Future<SmartIdSideCapture> call({
    required SmartIdSideCapture capture,
    required SessionEnhancementFilter filter,
  }) {
    return _repository.applyEnhancement(capture: capture, filter: filter);
  }
}
