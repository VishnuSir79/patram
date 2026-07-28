import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:patram/core/security/secure_storage.dart';
import 'package:patram/features/encrypted_continuity/data/repositories/android_backup_document_repository.dart';
import 'package:patram/features/encrypted_continuity/data/repositories/encrypted_backup_state_repository.dart';
import 'package:patram/features/encrypted_continuity/data/repositories/isolate_backup_archive_repository.dart';
import 'package:patram/features/encrypted_continuity/domain/entities/backup_archive.dart';
import 'package:patram/features/encrypted_continuity/domain/entities/backup_failure.dart';
import 'package:patram/features/encrypted_continuity/domain/repositories/backup_archive_repository.dart';
import 'package:patram/features/encrypted_continuity/domain/repositories/backup_collection_repository.dart';
import 'package:patram/features/encrypted_continuity/domain/repositories/backup_document_repository.dart';
import 'package:patram/features/encrypted_continuity/domain/repositories/backup_state_repository.dart';
import 'package:patram/features/encrypted_continuity/domain/usecases/validate_backup_passphrase.dart';
import 'package:patram/features/encrypted_continuity/presentation/providers/encrypted_continuity_state.dart';
import 'package:patram/features/library/presentation/providers/library_provider.dart';
import 'package:patram/features/premium/domain/entities/premium_entitlement.dart';
import 'package:patram/features/premium/domain/repositories/premium_access_repository.dart';
import 'package:patram/features/premium/presentation/providers/premium_provider.dart';

final backupArchiveRepositoryProvider = Provider<BackupArchiveRepository>((
  ref,
) {
  return IsolateBackupArchiveRepository();
});

final backupDocumentRepositoryProvider = Provider<BackupDocumentRepository>((
  ref,
) {
  return const AndroidBackupDocumentRepository();
});

final backupStateRepositoryProvider = Provider<BackupStateRepository>((ref) {
  return EncryptedBackupStateRepository(ref.watch(secureStorageProvider));
});

final backupCollectionRepositoryProvider = Provider<BackupCollectionRepository>(
  (ref) {
    return ref.watch(fileLibraryRepositoryProvider);
  },
);

final encryptedContinuityControllerProvider =
    NotifierProvider<EncryptedContinuityController, EncryptedContinuityState>(
      EncryptedContinuityController.new,
    );

final class EncryptedContinuityController
    extends Notifier<EncryptedContinuityState> {
  late final BackupArchiveRepository _archives;
  late final BackupDocumentRepository _documents;
  late final BackupStateRepository _stateRepository;
  late final BackupCollectionRepository _collection;
  late final PremiumAccessRepository _premiumAccess;
  final _validatePassphrase = const ValidateBackupPassphrase();
  StreamSubscription<BackupProgress>? _progressSubscription;
  Future<void> Function()? _cancelActive;

  @override
  EncryptedContinuityState build() {
    _archives = ref.watch(backupArchiveRepositoryProvider);
    _documents = ref.watch(backupDocumentRepositoryProvider);
    _stateRepository = ref.watch(backupStateRepositoryProvider);
    _collection = ref.watch(backupCollectionRepositoryProvider);
    _premiumAccess = ref.watch(premiumAccessRepositoryProvider);
    ref.onDispose(() {
      unawaited(_progressSubscription?.cancel());
      unawaited(_cancelActive?.call());
    });
    unawaited(Future<void>.microtask(load));
    return const EncryptedContinuityState.initial();
  }

  Future<void> load() async {
    state = state.copyWith(
      status: EncryptedContinuityStatus.loading,
      clearFailure: true,
      clearProgress: true,
      revision: state.revision + 1,
    );
    try {
      final stored = await _stateRepository.read();
      final snapshot = await _collection.read();
      final freshness = stored.lastCollectionFingerprint == null
          ? BackupFreshness.notCreated
          : stored.lastCollectionFingerprint == snapshot.fingerprint
          ? BackupFreshness.current
          : BackupFreshness.changesNotBackedUp;
      final resolved = stored.copyWith(freshness: freshness);
      final interrupted = stored.interruptedOperation;
      if (interrupted != null) {
        await _archives.clearTemporary();
        await _documents.clearImportedArchives();
      }
      if (!ref.mounted) {
        return;
      }
      state = state.copyWith(
        status: interrupted == null
            ? EncryptedContinuityStatus.ready
            : EncryptedContinuityStatus.interrupted,
        backupState: resolved,
        operation: interrupted,
        clearOperation: interrupted == null,
        clearProgress: true,
        clearFailure: true,
        revision: state.revision + 1,
      );
    } on Object {
      if (!ref.mounted) {
        return;
      }
      state = state.copyWith(
        status: EncryptedContinuityStatus.failed,
        failure: const BackupFailure(
          kind: BackupFailureKind.collectionUnavailable,
          code: 'backup_status_unavailable',
        ),
        revision: state.revision + 1,
      );
    }
  }

  Future<void> setStrategy(BackupStrategy strategy) async {
    if (state.isBusy || state.backupState.strategy == strategy) {
      return;
    }
    if (strategy == BackupStrategy.encryptedBackup &&
        !await _allows(PremiumFeature.encryptedBackup)) {
      _premiumRequired('premium_encrypted_backup_required');
      return;
    }
    final updated = state.backupState.copyWith(strategy: strategy);
    await _stateRepository.write(updated);
    state = state.copyWith(
      status: EncryptedContinuityStatus.ready,
      backupState: updated,
      revision: state.revision + 1,
    );
  }

  Future<bool> createBackup({
    required String passphrase,
    required String confirmation,
  }) async {
    if (state.isBusy) {
      return false;
    }
    if (!await _allows(PremiumFeature.encryptedBackup)) {
      _premiumRequired('premium_encrypted_backup_required');
      return false;
    }
    try {
      _validatePassphrase(passphrase, confirmation: confirmation);
    } on BackupFailure catch (failure) {
      _fail(failure);
      return false;
    }
    await _stateRepository.markOperation(BackupOperationKind.create);
    state = state.copyWith(
      status: EncryptedContinuityStatus.working,
      operation: BackupOperationKind.create,
      progress: const BackupProgress(
        phase: BackupOperationPhase.preparing,
        completedBytes: 0,
        totalBytes: 0,
      ),
      clearFailure: true,
      clearSummary: true,
      revision: state.revision + 1,
    );
    BackupArchiveOutput? output;
    try {
      final snapshot = await _collection.read();
      final job = _archives.create(
        collection: snapshot,
        passphrase: passphrase,
      );
      _bind(job);
      output = await job.result;
      _clearActiveJob();
      if (!ref.mounted) {
        return false;
      }
      state = state.copyWith(
        progress: BackupProgress(
          phase: BackupOperationPhase.awaitingDestination,
          completedBytes: output.summary.plaintextBytes,
          totalBytes: output.summary.plaintextBytes,
        ),
        revision: state.revision + 1,
      );
      final destination = await _documents.saveArchive(
        source: output.file,
        suggestedName: _suggestedName(output.summary.createdAt),
      );
      if (destination == null) {
        await _stateRepository.clearOperation();
        state = state.copyWith(
          status: EncryptedContinuityStatus.cancelled,
          clearOperation: true,
          clearProgress: true,
          revision: state.revision + 1,
        );
        return false;
      }
      final stored = BackupState(
        strategy: BackupStrategy.encryptedBackup,
        freshness: BackupFreshness.current,
        lastSuccessfulAt: DateTime.now().toUtc(),
        lastCollectionFingerprint: snapshot.fingerprint,
        interruptedOperation: null,
      );
      await _stateRepository.write(stored);
      state = state.copyWith(
        status: EncryptedContinuityStatus.completed,
        backupState: stored,
        lastSummary: output.summary,
        clearOperation: true,
        clearProgress: true,
        clearFailure: true,
        revision: state.revision + 1,
      );
      return true;
    } on BackupFailure catch (failure) {
      await _stateRepository.clearOperation();
      _fail(failure);
      return false;
    } on Object {
      await _stateRepository.clearOperation();
      _fail(
        const BackupFailure(
          kind: BackupFailureKind.unknown,
          code: 'backup_create_failed',
        ),
      );
      return false;
    } finally {
      _clearActiveJob();
      if (output != null) {
        await _archives.discard(output.file);
      }
    }
  }

  Future<bool> restoreBackup({required String passphrase}) async {
    if (state.isBusy) {
      return false;
    }
    if (!await _allows(PremiumFeature.encryptedRestore)) {
      _premiumRequired('premium_encrypted_restore_required');
      return false;
    }
    try {
      _validatePassphrase(passphrase);
    } on BackupFailure catch (failure) {
      _fail(failure);
      return false;
    }
    final selected = await _documents.selectArchive();
    if (selected == null) {
      state = state.copyWith(
        status: EncryptedContinuityStatus.cancelled,
        clearFailure: true,
        revision: state.revision + 1,
      );
      return false;
    }
    await _stateRepository.markOperation(BackupOperationKind.restore);
    state = state.copyWith(
      status: EncryptedContinuityStatus.working,
      operation: BackupOperationKind.restore,
      progress: const BackupProgress(
        phase: BackupOperationPhase.readingArchive,
        completedBytes: 0,
        totalBytes: 0,
      ),
      clearFailure: true,
      clearSummary: true,
      revision: state.revision + 1,
    );
    BackupRestoreOutput? restored;
    try {
      final job = _archives.restore(archive: selected, passphrase: passphrase);
      _bind(job);
      restored = await job.result;
      _clearActiveJob();
      if (!ref.mounted) {
        return false;
      }
      state = state.copyWith(
        progress: BackupProgress(
          phase: BackupOperationPhase.committing,
          completedBytes: restored.summary.plaintextBytes,
          totalBytes: restored.summary.plaintextBytes,
        ),
        revision: state.revision + 1,
      );
      await _collection.replace(restored.collection);
      final stored = BackupState(
        strategy: BackupStrategy.encryptedBackup,
        freshness: BackupFreshness.current,
        lastSuccessfulAt: DateTime.now().toUtc(),
        lastCollectionFingerprint: restored.collection.fingerprint,
        interruptedOperation: null,
      );
      await _stateRepository.write(stored);
      ref.invalidate(libraryControllerProvider);
      state = state.copyWith(
        status: EncryptedContinuityStatus.completed,
        backupState: stored,
        lastSummary: restored.summary,
        clearOperation: true,
        clearProgress: true,
        clearFailure: true,
        revision: state.revision + 1,
      );
      return true;
    } on BackupFailure catch (failure) {
      await _stateRepository.clearOperation();
      _fail(failure);
      return false;
    } on Object {
      await _stateRepository.clearOperation();
      _fail(
        const BackupFailure(
          kind: BackupFailureKind.unknown,
          code: 'backup_restore_failed',
        ),
      );
      return false;
    } finally {
      _clearActiveJob();
      if (restored != null) {
        await _archives.discard(restored.stagingDirectory);
      }
      await _documents.discardImportedArchive(selected);
    }
  }

  Future<void> cancel() async {
    final cancel = _cancelActive;
    if (cancel == null) {
      return;
    }
    await cancel();
  }

  Future<void> dismissOutcome() async {
    if (state.status == EncryptedContinuityStatus.interrupted) {
      await _stateRepository.clearOperation();
    }
    state = state.copyWith(
      status: EncryptedContinuityStatus.ready,
      clearOperation: true,
      clearProgress: true,
      clearFailure: true,
      clearSummary: true,
      backupState: state.backupState.copyWith(clearInterruptedOperation: true),
      revision: state.revision + 1,
    );
  }

  void _bind<T>(BackupJob<T> job) {
    _cancelActive = job.cancel;
    _progressSubscription = job.progress.listen((progress) {
      if (!ref.mounted) {
        return;
      }
      state = state.copyWith(progress: progress, revision: state.revision + 1);
    });
  }

  void _clearActiveJob() {
    unawaited(_progressSubscription?.cancel());
    _progressSubscription = null;
    _cancelActive = null;
  }

  void _fail(BackupFailure failure) {
    if (!ref.mounted) {
      return;
    }
    state = state.copyWith(
      status: failure.kind == BackupFailureKind.cancelled
          ? EncryptedContinuityStatus.cancelled
          : EncryptedContinuityStatus.failed,
      failure: failure,
      clearOperation: true,
      clearProgress: true,
      revision: state.revision + 1,
    );
  }

  Future<bool> _allows(PremiumFeature feature) async {
    final entitlement = await _premiumAccess.read();
    return entitlement.allows(feature);
  }

  void _premiumRequired(String code) {
    _fail(BackupFailure(kind: BackupFailureKind.premiumRequired, code: code));
  }
}

String _suggestedName(DateTime createdAt) {
  final local = createdAt.toLocal();
  String two(int value) => value.toString().padLeft(2, '0');
  return 'Patram-Backup-${local.year}-${two(local.month)}-${two(local.day)}.ptrb';
}
