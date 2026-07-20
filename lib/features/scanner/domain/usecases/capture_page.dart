import 'package:patram/features/scanner/domain/entities/captured_page.dart';
import 'package:patram/features/scanner/domain/repositories/scanner_repository.dart';

/// Captures one raw camera page.
final class CapturePage {
  /// Creates the use case.
  const CapturePage(this._repository);

  final ScannerRepository _repository;

  /// Captures a page after an explicit user action.
  Future<CapturedPage> call() => _repository.capturePage();
}
