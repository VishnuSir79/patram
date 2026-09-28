import 'package:patram/core/diagnostics/pipeline_timing.dart';
import 'package:patram/features/scanner/data/datasources/document_crop_engine.dart';
import 'package:patram/features/scanner/domain/entities/captured_page.dart';
import 'package:patram/features/scanner/domain/entities/document_geometry.dart';
import 'package:patram/features/scanner/domain/entities/prepared_page.dart';
import 'package:patram/features/scanner/domain/entities/scanner_failure.dart';
import 'package:patram/features/scanner/domain/repositories/document_crop_repository.dart';

/// Production repository mapping crop-engine failures to scanner failures.
final class DocumentCropRepositoryImpl implements DocumentCropRepository {
  /// Creates the repository.
  const DocumentCropRepositoryImpl(this._engine, this._clock);

  final DocumentCropEngine _engine;
  final DateTime Function() _clock;

  @override
  Future<PreparedPage> correctPerspective({
    required CapturedPage original,
    required DocumentCorners corners,
    required int quarterTurns,
  }) async {
    try {
      final result = await PipelineTiming.measure(
        'scanner.image_processing.perspective_correction',
        () => _engine.correct(
          originalUri: original.uri,
          corners: corners,
          quarterTurns: quarterTurns,
        ),
      );
      return PreparedPage(
        uri: result.uri,
        source: original.source,
        createdAt: _clock().toUtc(),
        imageSize: result.imageSize,
      );
    } on Object {
      throw const ScannerFailure(
        kind: ScannerFailureKind.cropFailed,
        code: 'perspective_correction_failed',
      );
    }
  }

  @override
  Future<void> discardAsset(Uri uri) async {
    try {
      await _engine.discard(uri);
    } on Object {
      throw const ScannerFailure(
        kind: ScannerFailureKind.storageFailed,
        code: 'scanner_staging_cleanup_failed',
      );
    }
  }
}
