import 'package:patram/features/encrypted_continuity/domain/entities/backup_archive.dart';
import 'package:patram/features/encrypted_continuity/domain/entities/backup_failure.dart';

enum EncryptedContinuityStatus {
  loading,
  ready,
  working,
  completed,
  cancelled,
  interrupted,
  failed,
}

final class EncryptedContinuityState {
  const EncryptedContinuityState({
    required this.status,
    required this.backupState,
    required this.operation,
    required this.progress,
    required this.lastSummary,
    required this.failure,
    required this.revision,
  });

  const EncryptedContinuityState.initial()
    : status = EncryptedContinuityStatus.loading,
      backupState = const BackupState.initial(),
      operation = null,
      progress = null,
      lastSummary = null,
      failure = null,
      revision = 0;

  final EncryptedContinuityStatus status;
  final BackupState backupState;
  final BackupOperationKind? operation;
  final BackupProgress? progress;
  final BackupArchiveSummary? lastSummary;
  final BackupFailure? failure;
  final int revision;

  bool get isBusy => status == EncryptedContinuityStatus.working;

  EncryptedContinuityState copyWith({
    EncryptedContinuityStatus? status,
    BackupState? backupState,
    BackupOperationKind? operation,
    bool clearOperation = false,
    BackupProgress? progress,
    bool clearProgress = false,
    BackupArchiveSummary? lastSummary,
    bool clearSummary = false,
    BackupFailure? failure,
    bool clearFailure = false,
    int? revision,
  }) {
    return EncryptedContinuityState(
      status: status ?? this.status,
      backupState: backupState ?? this.backupState,
      operation: clearOperation ? null : operation ?? this.operation,
      progress: clearProgress ? null : progress ?? this.progress,
      lastSummary: clearSummary ? null : lastSummary ?? this.lastSummary,
      failure: clearFailure ? null : failure ?? this.failure,
      revision: revision ?? this.revision,
    );
  }
}
