import 'package:patram/features/document_session/domain/entities/scan_session.dart';

abstract interface class ScanSessionRecoveryRepository {
  Future<ScanSession> secureImages(ScanSession session);

  Future<ScanSession?> read();

  Future<void> save(ScanSession session);

  Future<void> clear();
}
