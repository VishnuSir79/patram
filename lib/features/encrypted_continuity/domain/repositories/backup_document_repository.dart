abstract interface class BackupDocumentRepository {
  Future<Uri?> saveArchive({
    required Uri source,
    required String suggestedName,
  });

  Future<Uri?> selectArchive();

  Future<void> discardImportedArchive(Uri archive);

  Future<void> clearImportedArchives();
}
