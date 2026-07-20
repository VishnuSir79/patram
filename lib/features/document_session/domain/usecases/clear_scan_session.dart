import 'package:patram/features/document_session/domain/repositories/scan_session_repository.dart';

/// Clears the active session snapshot without destroying reversible assets.
final class ClearScanSession {
  /// Creates the use case.
  const ClearScanSession(this._repository);

  final ScanSessionRepository _repository;

  /// Clears the active repository snapshot.
  void call() => _repository.clearActive();
}
