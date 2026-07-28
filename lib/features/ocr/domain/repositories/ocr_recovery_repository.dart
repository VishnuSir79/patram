import 'package:patram/features/ocr/presentation/providers/ocr_state.dart';

final class OcrRecoverySource {
  const OcrRecoverySource({
    required this.pageId,
    required this.pageIndex,
    required this.imageUri,
    required this.rotationDegrees,
  });

  final String pageId;
  final int pageIndex;
  final Uri imageUri;
  final int rotationDegrees;
}

final class OcrRecoverySnapshot {
  OcrRecoverySnapshot({
    required this.state,
    required List<OcrRecoverySource> sources,
  }) : sources = List.unmodifiable(sources);

  final OcrState state;
  final List<OcrRecoverySource> sources;
}

abstract interface class OcrRecoveryRepository {
  Future<OcrRecoverySnapshot?> read();

  Future<void> save(OcrState state, List<OcrRecoverySource> sources);

  Future<void> clear();
}
