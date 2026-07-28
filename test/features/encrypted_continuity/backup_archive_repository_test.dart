import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:patram/core/security/secure_storage.dart';
import 'package:patram/features/document_session/domain/entities/session_image.dart';
import 'package:patram/features/encrypted_continuity/data/repositories/encrypted_backup_state_repository.dart';
import 'package:patram/features/encrypted_continuity/data/repositories/isolate_backup_archive_repository.dart';
import 'package:patram/features/encrypted_continuity/domain/entities/backup_archive.dart';
import 'package:patram/features/encrypted_continuity/domain/entities/backup_failure.dart';
import 'package:patram/features/library/domain/entities/library_document.dart';

void main() {
  test('AES-256 archive restores ordered images, text, and metadata', () async {
    final fixture = await _Fixture.create();
    addTearDown(fixture.dispose);
    final createJob = fixture.repository.create(
      collection: fixture.collection,
      passphrase: _passphrase,
    );
    final progress = createJob.progress.toList();
    final archive = await createJob.result;

    expect(archive.summary.formatVersion, 1);
    expect(archive.summary.documentCount, 1);
    expect(archive.summary.pageCount, 1);
    expect((await progress).last.fraction, 1);

    final restoreJob = fixture.repository.restore(
      archive: archive.file,
      passphrase: _passphrase,
    );
    final restored = await restoreJob.result;
    final document = restored.collection.documents.single;
    final page = document.pages.single;

    expect(document.title, 'Private note');
    expect(document.tags, ['important']);
    expect(page.ocrText, 'निजी text');
    expect(await File.fromUri(page.originalImage.uri).readAsBytes(), [
      1,
      2,
      3,
      4,
    ]);
    expect(await File.fromUri(page.approvedImage.uri).readAsBytes(), [5, 6, 7]);
    await fixture.repository.discard(restored.stagingDirectory);
  });

  test('wrong passphrase and ciphertext tampering fail closed', () async {
    final fixture = await _Fixture.create();
    addTearDown(fixture.dispose);
    final archive = await fixture.repository
        .create(collection: fixture.collection, passphrase: _passphrase)
        .result;

    await expectLater(
      fixture.repository
          .restore(archive: archive.file, passphrase: 'incorrect-passphrase')
          .result,
      throwsA(
        isA<BackupFailure>().having(
          (failure) => failure.kind,
          'kind',
          BackupFailureKind.wrongPassphraseOrTampered,
        ),
      ),
    );

    final file = File.fromUri(archive.file);
    final bytes = await file.readAsBytes();
    bytes[bytes.length - 20] ^= 0x01;
    await file.writeAsBytes(bytes, flush: true);

    await expectLater(
      fixture.repository
          .restore(archive: archive.file, passphrase: _passphrase)
          .result,
      throwsA(
        isA<BackupFailure>().having(
          (failure) => failure.kind,
          'kind',
          BackupFailureKind.wrongPassphraseOrTampered,
        ),
      ),
    );
  });

  test('cancellation removes the partial archive', () async {
    final fixture = await _Fixture.create();
    addTearDown(fixture.dispose);
    final job = fixture.repository.create(
      collection: fixture.collection,
      passphrase: _passphrase,
    );
    final cancellation = expectLater(
      job.result,
      throwsA(
        isA<BackupFailure>().having(
          (failure) => failure.kind,
          'kind',
          BackupFailureKind.cancelled,
        ),
      ),
    );
    await job.cancel();
    await cancellation;
    final operationRoot = Directory(
      '${fixture.directory.path}${Platform.pathSeparator}patram_backup_v1',
    );
    final entries = operationRoot.existsSync()
        ? operationRoot.listSync()
        : const <FileSystemEntity>[];
    expect(entries, isEmpty);
  });

  test('encrypted operation journal detects process interruption', () async {
    final storage = VolatileSecureStorage();
    final firstProcess = EncryptedBackupStateRepository(storage);
    await firstProcess.markOperation(BackupOperationKind.restore);

    final restartedProcess = EncryptedBackupStateRepository(storage);
    final recovered = await restartedProcess.read();

    expect(recovered.interruptedOperation, BackupOperationKind.restore);
    await restartedProcess.clearOperation();
    expect((await restartedProcess.read()).interruptedOperation, isNull);
  });
}

const _passphrase = 'correct horse battery staple';

final class _Fixture {
  const _Fixture({
    required this.directory,
    required this.repository,
    required this.collection,
  });

  final Directory directory;
  final IsolateBackupArchiveRepository repository;
  final BackupCollection collection;

  static Future<_Fixture> create() async {
    final directory = await Directory.systemTemp.createTemp(
      'patram-backup-test-',
    );
    final original = File(
      '${directory.path}${Platform.pathSeparator}original.bin',
    );
    final approved = File(
      '${directory.path}${Platform.pathSeparator}approved.bin',
    );
    await original.writeAsBytes([1, 2, 3, 4], flush: true);
    await approved.writeAsBytes([5, 6, 7], flush: true);
    final page = LibraryDocumentPage(
      pageId: 'page-1',
      pageIndex: 0,
      originalImage: SessionImageReference(
        uri: original.uri,
        width: 100,
        height: 200,
      ),
      approvedImage: SessionImageReference(
        uri: approved.uri,
        width: 96,
        height: 196,
      ),
      rotationQuarterTurns: 1,
      ocrText: 'निजी text',
    );
    final document = LibraryDocument(
      documentId: 'document-1',
      title: 'Private note',
      createdAt: DateTime.utc(2026, 7, 27, 10),
      updatedAt: DateTime.utc(2026, 7, 27, 11),
      lastOpenedAt: DateTime.utc(2026, 7, 27, 12),
      isFavorite: true,
      tags: ['important'],
      pages: [page],
    );
    return _Fixture(
      directory: directory,
      repository: IsolateBackupArchiveRepository(
        config: const BackupArchiveCryptographyConfig(
          memoryKibibytes: 64,
          iterations: 2,
          minimumAcceptedMemoryKibibytes: 64,
        ),
        temporaryDirectory: () async => directory,
      ),
      collection: BackupCollection(
        documents: [document],
        fingerprint: 'collection-fingerprint',
      ),
    );
  }

  Future<void> dispose() async {
    if (directory.existsSync()) {
      await directory.delete(recursive: true);
    }
  }
}
