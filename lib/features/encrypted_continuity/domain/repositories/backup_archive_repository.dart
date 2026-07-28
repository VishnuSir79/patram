import 'package:patram/features/encrypted_continuity/domain/entities/backup_archive.dart';

abstract interface class BackupJob<T> {
  Stream<BackupProgress> get progress;

  Future<T> get result;

  Future<void> cancel();
}

abstract interface class BackupArchiveRepository {
  BackupJob<BackupArchiveOutput> create({
    required BackupCollection collection,
    required String passphrase,
  });

  BackupJob<BackupRestoreOutput> restore({
    required Uri archive,
    required String passphrase,
  });

  Future<void> discard(Uri uri);

  Future<void> clearTemporary();
}
