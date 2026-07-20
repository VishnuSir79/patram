import 'package:patram/features/document_session/domain/entities/scan_session.dart';

/// Replaceable storage boundary for the active pre-processing session.
abstract interface class ScanSessionRepository {
  /// Reads the active session held by this application process.
  ScanSession? readActive();

  /// Atomically replaces the active session snapshot.
  void saveActive(ScanSession session);

  /// Clears the active snapshot without deleting referenced source assets.
  void clearActive();
}
