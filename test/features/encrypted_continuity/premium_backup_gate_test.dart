import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patram/features/encrypted_continuity/domain/entities/backup_archive.dart';
import 'package:patram/features/encrypted_continuity/domain/entities/backup_failure.dart';
import 'package:patram/features/encrypted_continuity/domain/repositories/backup_collection_repository.dart';
import 'package:patram/features/encrypted_continuity/domain/repositories/backup_state_repository.dart';
import 'package:patram/features/encrypted_continuity/presentation/providers/encrypted_continuity_provider.dart';
import 'package:patram/features/encrypted_continuity/presentation/providers/encrypted_continuity_state.dart';
import 'package:patram/features/premium/presentation/providers/premium_provider.dart';

import '../premium/premium_test_doubles.dart';

void main() {
  test('Free cannot create or restore an encrypted backup', () async {
    final container = ProviderContainer(
      overrides: [
        backupStateRepositoryProvider.overrideWithValue(
          _BackupStateRepository(),
        ),
        backupCollectionRepositoryProvider.overrideWithValue(
          _BackupCollectionRepository(),
        ),
        premiumAccessRepositoryProvider.overrideWithValue(
          StaticPremiumAccessRepository(premium: false),
        ),
      ],
    );
    addTearDown(container.dispose);
    final controller = container.read(
      encryptedContinuityControllerProvider.notifier,
    );
    for (var attempt = 0; attempt < 20; attempt += 1) {
      if (container.read(encryptedContinuityControllerProvider).status ==
          EncryptedContinuityStatus.ready) {
        break;
      }
      await Future<void>.delayed(Duration.zero);
    }

    expect(
      await controller.createBackup(
        passphrase: 'correct horse battery staple',
        confirmation: 'correct horse battery staple',
      ),
      isFalse,
    );
    expect(
      container.read(encryptedContinuityControllerProvider).failure?.kind,
      BackupFailureKind.premiumRequired,
    );

    await controller.dismissOutcome();
    expect(
      await controller.restoreBackup(
        passphrase: 'correct horse battery staple',
      ),
      isFalse,
    );
    expect(
      container.read(encryptedContinuityControllerProvider).failure?.kind,
      BackupFailureKind.premiumRequired,
    );
  });
}

final class _BackupStateRepository implements BackupStateRepository {
  BackupState state = const BackupState.initial();

  @override
  Future<void> clearOperation() async {}

  @override
  Future<void> markOperation(BackupOperationKind operation) async {}

  @override
  Future<BackupState> read() async => state;

  @override
  Future<void> write(BackupState state) async {
    this.state = state;
  }
}

final class _BackupCollectionRepository implements BackupCollectionRepository {
  @override
  Future<BackupCollection> read() async {
    return BackupCollection(documents: const [], fingerprint: 'empty');
  }

  @override
  Future<void> replace(BackupCollection collection) async {}
}
