import 'dart:typed_data';

import 'package:patram/features/document_session/domain/entities/session_image.dart';

/// Bounded representations used by the review UI.
enum SessionImageVariant { thumbnail, preview }

/// Replaceable boundary for lazy, bounded page-image decoding.
abstract interface class SessionImageRepository {
  /// Loads an encoded derivative suitable for [variant].
  Future<Uint8List> load(
    SessionImageReference image,
    SessionImageVariant variant,
  );

  /// Clears generated derivatives and in-memory image data.
  void clearCache();
}
