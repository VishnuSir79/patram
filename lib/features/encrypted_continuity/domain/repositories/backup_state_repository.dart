import 'package:patram/features/encrypted_continuity/domain/entities/backup_archive.dart';

abstract interface class BackupStateRepository {
  Future<BackupState> read();

  Future<void> write(BackupState state);

  Future<void> markOperation(BackupOperationKind operation);

  Future<void> clearOperation();
}
