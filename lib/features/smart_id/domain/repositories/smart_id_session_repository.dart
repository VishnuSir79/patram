import 'package:patram/features/smart_id/domain/entities/smart_id_document.dart';

/// Local Smart ID draft persistence boundary.
abstract interface class SmartIdSessionRepository {
  /// Reads the active draft, if one exists.
  SmartIdSession? readActive();

  /// Atomically replaces the active draft.
  void saveActive(SmartIdSession session);

  /// Clears only Smart ID draft metadata.
  void clearActive();
}
