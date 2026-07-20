import 'package:patram/features/document_session/domain/entities/scan_session.dart';
import 'package:patram/features/document_session/domain/repositories/scan_session_repository.dart';

/// Process-lifetime repository for the active pre-OCR session snapshot.
final class MemoryScanSessionRepository implements ScanSessionRepository {
  ScanSession? _active;

  @override
  void clearActive() {
    _active = null;
  }

  @override
  ScanSession? readActive() => _active;

  @override
  void saveActive(ScanSession session) {
    _active = session;
  }
}
