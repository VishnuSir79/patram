import 'package:patram/features/scanner/domain/entities/captured_page.dart';
import 'package:patram/features/scanner/domain/repositories/scanner_repository.dart';

/// Imports one user-selected image through a system surface.
final class ImportPage {
  /// Creates the use case.
  const ImportPage(this._repository);

  final ScannerRepository _repository;

  /// Opens the system picker and returns null when the user cancels.
  Future<CapturedPage?> call() => _repository.importPage();
}

/// Recovers a completed picker result after activity recreation.
final class RecoverInterruptedImport {
  /// Creates the use case.
  const RecoverInterruptedImport(this._repository);

  final ScannerRepository _repository;

  /// Returns the recovered page, or null when no result was pending.
  Future<CapturedPage?> call() => _repository.recoverInterruptedImport();
}
