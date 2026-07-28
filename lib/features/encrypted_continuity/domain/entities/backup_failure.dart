enum BackupFailureKind {
  cancelled,
  invalidPassphrase,
  wrongPassphraseOrTampered,
  unsupportedVersion,
  invalidArchive,
  destinationUnavailable,
  insufficientStorage,
  collectionUnavailable,
  premiumRequired,
  operationInProgress,
  unknown,
}

final class BackupFailure implements Exception {
  const BackupFailure({required this.kind, required this.code});

  final BackupFailureKind kind;
  final String code;

  @override
  String toString() => 'BackupFailure($code)';
}
