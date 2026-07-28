import 'package:patram/features/library/domain/entities/library_document.dart';

enum BackupStrategy { localOnly, encryptedBackup }

enum BackupFreshness { notCreated, current, changesNotBackedUp }

enum BackupOperationKind { create, restore }

enum BackupOperationPhase {
  idle,
  preparing,
  derivingKey,
  encrypting,
  awaitingDestination,
  readingArchive,
  verifying,
  committing,
  completed,
  cancelled,
  interrupted,
  failed,
}

final class BackupCollection {
  BackupCollection({
    required List<LibraryDocument> documents,
    required this.fingerprint,
  }) : documents = List.unmodifiable(documents);

  final List<LibraryDocument> documents;
  final String fingerprint;

  int get pageCount =>
      documents.fold(0, (total, document) => total + document.pageCount);
}

final class BackupArchiveSummary {
  const BackupArchiveSummary({
    required this.formatVersion,
    required this.createdAt,
    required this.documentCount,
    required this.pageCount,
    required this.plaintextBytes,
    required this.collectionFingerprint,
  });

  final int formatVersion;
  final DateTime createdAt;
  final int documentCount;
  final int pageCount;
  final int plaintextBytes;
  final String collectionFingerprint;
}

final class BackupArchiveOutput {
  const BackupArchiveOutput({required this.file, required this.summary});

  final Uri file;
  final BackupArchiveSummary summary;
}

final class BackupRestoreOutput {
  const BackupRestoreOutput({
    required this.collection,
    required this.stagingDirectory,
    required this.summary,
  });

  final BackupCollection collection;
  final Uri stagingDirectory;
  final BackupArchiveSummary summary;
}

final class BackupProgress {
  const BackupProgress({
    required this.phase,
    required this.completedBytes,
    required this.totalBytes,
  });

  final BackupOperationPhase phase;
  final int completedBytes;
  final int totalBytes;

  double get fraction {
    if (totalBytes <= 0) {
      return 0;
    }
    return (completedBytes / totalBytes).clamp(0, 1);
  }
}

final class BackupState {
  const BackupState({
    required this.strategy,
    required this.freshness,
    required this.lastSuccessfulAt,
    required this.lastCollectionFingerprint,
    required this.interruptedOperation,
  });

  const BackupState.initial()
    : strategy = BackupStrategy.localOnly,
      freshness = BackupFreshness.notCreated,
      lastSuccessfulAt = null,
      lastCollectionFingerprint = null,
      interruptedOperation = null;

  final BackupStrategy strategy;
  final BackupFreshness freshness;
  final DateTime? lastSuccessfulAt;
  final String? lastCollectionFingerprint;
  final BackupOperationKind? interruptedOperation;

  BackupState copyWith({
    BackupStrategy? strategy,
    BackupFreshness? freshness,
    DateTime? lastSuccessfulAt,
    String? lastCollectionFingerprint,
    BackupOperationKind? interruptedOperation,
    bool clearInterruptedOperation = false,
  }) {
    return BackupState(
      strategy: strategy ?? this.strategy,
      freshness: freshness ?? this.freshness,
      lastSuccessfulAt: lastSuccessfulAt ?? this.lastSuccessfulAt,
      lastCollectionFingerprint:
          lastCollectionFingerprint ?? this.lastCollectionFingerprint,
      interruptedOperation: clearInterruptedOperation
          ? null
          : interruptedOperation ?? this.interruptedOperation,
    );
  }
}
