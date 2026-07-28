import 'package:patram/features/scanner/domain/entities/prepared_page.dart';

final class ScannerRecoverySnapshot {
  const ScannerRecoverySnapshot({required this.batch, required this.cropDraft});

  final ScanBatch batch;
  final CropReviewDraft? cropDraft;
}

abstract interface class ScannerRecoveryRepository {
  Future<ScannerRecoverySnapshot?> read({required int maximumPages});

  Future<PreparedPage> securePreparedPage(PreparedPage page);

  Future<CropReviewDraft> secureCropDraft(CropReviewDraft draft);

  Future<void> save(ScannerRecoverySnapshot snapshot);

  Future<void> clear();
}
