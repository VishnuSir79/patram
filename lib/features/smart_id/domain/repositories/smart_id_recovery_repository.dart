import 'package:patram/features/smart_id/domain/entities/smart_id_document.dart';

abstract interface class SmartIdRecoveryRepository {
  Future<SmartIdSession> secureImages(SmartIdSession session);

  Future<SmartIdSession?> read();

  Future<void> save(SmartIdSession session);

  Future<void> clear();
}
