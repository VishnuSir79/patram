import 'dart:io';

import 'package:patram/features/document_session/domain/entities/session_image.dart';
import 'package:patram/features/smart_id/data/datasources/smart_id_composition_data_source.dart';
import 'package:patram/features/smart_id/domain/entities/smart_id_failure.dart';
import 'package:patram/features/smart_id/domain/entities/smart_id_layout.dart';
import 'package:patram/features/smart_id/domain/repositories/smart_id_composition_repository.dart';

/// Maps Smart ID composition requests to the background raster adapter.
final class SmartIdCompositionRepositoryImpl
    implements SmartIdCompositionRepository {
  /// Creates the repository.
  const SmartIdCompositionRepositoryImpl(this._dataSource, this._clock);

  final SmartIdCompositionDataSource _dataSource;
  final DateTime Function() _clock;

  @override
  Future<SmartIdComposition> compose(SmartIdCompositionRequest request) async {
    if (request.images.any((input) => input.image.uri.scheme != 'file')) {
      throw const SmartIdFailure(
        kind: SmartIdFailureKind.invalidInput,
        code: 'smart_id_composition_source_not_local',
      );
    }
    try {
      final directory = Directory(
        '${Directory.systemTemp.path}${Platform.pathSeparator}'
        'patram_smart_id_compositions',
      );
      await directory.create(recursive: true);
      final outputPath =
          '${directory.path}${Platform.pathSeparator}'
          '${request.compositionId}.jpg';
      final placements = {
        for (final placement in request.layout.placements)
          placement.side: placement,
      };
      final result = await _dataSource.compose(
        SmartIdCompositionDataRequest(
          outputPath: outputPath,
          inputs: request.images
              .map((input) {
                final placement = placements[input.side]!;
                return SmartIdCompositionInputData(
                  path: input.image.uri.toFilePath(),
                  quarterTurns: input.quarterTurns,
                  leftMillimeters: placement.leftMillimeters,
                  topMillimeters: placement.topMillimeters,
                  widthMillimeters: placement.widthMillimeters,
                  heightMillimeters: placement.heightMillimeters,
                );
              })
              .toList(growable: false),
        ),
      );
      return SmartIdComposition(
        compositionId: request.compositionId,
        sessionId: request.sessionId,
        image: SessionImageReference(
          uri: Uri.file(result.path),
          width: result.width,
          height: result.height,
        ),
        layout: request.layout,
        createdAt: _clock().toUtc(),
      );
    } on SmartIdFailure {
      rethrow;
    } on Object {
      throw const SmartIdFailure(
        kind: SmartIdFailureKind.compositionFailed,
        code: 'smart_id_composition_failed',
      );
    }
  }

  @override
  Future<void> discard(SmartIdComposition composition) async {
    try {
      await _dataSource.discard(composition.image.uri.toFilePath());
    } on Object {
      throw const SmartIdFailure(
        kind: SmartIdFailureKind.storageFailed,
        code: 'smart_id_composition_cleanup_failed',
      );
    }
  }
}
