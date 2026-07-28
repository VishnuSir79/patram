import 'package:patram/core/security/secure_storage.dart';
import 'package:patram/features/encrypted_continuity/domain/entities/backup_archive.dart';
import 'package:patram/features/encrypted_continuity/domain/repositories/backup_state_repository.dart';

final class EncryptedBackupStateRepository implements BackupStateRepository {
  const EncryptedBackupStateRepository(this._storage);

  static const _recordId = 'backup/state_v1';

  final SecureStorage _storage;

  @override
  Future<BackupState> read() async {
    final value = await _storage.readJson(_recordId);
    if (value == null) {
      return const BackupState.initial();
    }
    final operationName = value['activeOperation'] as String?;
    return BackupState(
      strategy: BackupStrategy.values.byName(
        value['strategy'] as String? ?? BackupStrategy.localOnly.name,
      ),
      freshness: BackupFreshness.values.byName(
        value['freshness'] as String? ?? BackupFreshness.notCreated.name,
      ),
      lastSuccessfulAt: value['lastSuccessfulAt'] == null
          ? null
          : DateTime.parse(value['lastSuccessfulAt']! as String),
      lastCollectionFingerprint: value['lastCollectionFingerprint'] as String?,
      interruptedOperation: operationName == null
          ? null
          : BackupOperationKind.values.byName(operationName),
    );
  }

  @override
  Future<void> write(BackupState state) {
    return _storage.writeJson(_recordId, <String, Object?>{
      'schemaVersion': 1,
      'strategy': state.strategy.name,
      'freshness': state.freshness.name,
      'lastSuccessfulAt': state.lastSuccessfulAt?.toUtc().toIso8601String(),
      'lastCollectionFingerprint': state.lastCollectionFingerprint,
      'activeOperation': state.interruptedOperation?.name,
    });
  }

  @override
  Future<void> markOperation(BackupOperationKind operation) async {
    final current = await read();
    await write(current.copyWith(interruptedOperation: operation));
  }

  @override
  Future<void> clearOperation() async {
    final current = await read();
    await write(current.copyWith(clearInterruptedOperation: true));
  }
}
