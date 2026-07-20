import 'package:patram/features/scanner/domain/entities/captured_page.dart';
import 'package:patram/features/scanner/domain/entities/document_geometry.dart';
import 'package:patram/features/scanner/domain/entities/prepared_page.dart';

/// Replaceable boundary for high-resolution perspective correction.
abstract interface class DocumentCropRepository {
  /// Flattens [original] using the reviewed corners and rotation.
  Future<PreparedPage> correctPerspective({
    required CapturedPage original,
    required DocumentCorners corners,
    required int quarterTurns,
  });

  /// Removes one scanner-owned staging asset when it is no longer needed.
  Future<void> discardAsset(Uri uri);
}
