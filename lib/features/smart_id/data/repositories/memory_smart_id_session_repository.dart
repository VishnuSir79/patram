import 'package:patram/features/smart_id/domain/entities/smart_id_document.dart';
import 'package:patram/features/smart_id/domain/repositories/smart_id_session_repository.dart';

/// Process-local Smart ID draft repository retained across navigation.
final class MemorySmartIdSessionRepository implements SmartIdSessionRepository {
  SmartIdSession? _active;

  @override
  SmartIdSession? readActive() => _active;

  @override
  void saveActive(SmartIdSession session) {
    _active = session;
  }

  @override
  void clearActive() {
    _active = null;
  }
}
