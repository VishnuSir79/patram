import 'package:patram/features/encrypted_continuity/domain/entities/backup_archive.dart';

abstract interface class BackupCollectionRepository {
  Future<BackupCollection> read();

  Future<void> replace(BackupCollection collection);
}
