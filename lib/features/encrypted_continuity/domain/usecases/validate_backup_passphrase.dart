import 'package:patram/features/encrypted_continuity/domain/entities/backup_failure.dart';

final class ValidateBackupPassphrase {
  const ValidateBackupPassphrase();

  void call(String passphrase, {String? confirmation}) {
    if (passphrase.length < 12 || passphrase.length > 256) {
      throw const BackupFailure(
        kind: BackupFailureKind.invalidPassphrase,
        code: 'backup_passphrase_length',
      );
    }
    if (confirmation != null && passphrase != confirmation) {
      throw const BackupFailure(
        kind: BackupFailureKind.invalidPassphrase,
        code: 'backup_passphrase_mismatch',
      );
    }
  }
}
