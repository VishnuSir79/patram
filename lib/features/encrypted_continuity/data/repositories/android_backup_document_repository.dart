import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:patram/features/encrypted_continuity/domain/entities/backup_failure.dart';
import 'package:patram/features/encrypted_continuity/domain/repositories/backup_document_repository.dart';

final class AndroidBackupDocumentRepository
    implements BackupDocumentRepository {
  const AndroidBackupDocumentRepository();

  static const _channel = MethodChannel('in.patram.app/backup_documents');

  @override
  Future<Uri?> saveArchive({
    required Uri source,
    required String suggestedName,
  }) async {
    if (!Platform.isAndroid || !source.isScheme('file')) {
      throw const BackupFailure(
        kind: BackupFailureKind.destinationUnavailable,
        code: 'backup_destination_unsupported',
      );
    }
    try {
      final value = await _channel.invokeMethod<String>(
        'saveArchive',
        <String, Object?>{
          'sourcePath': source.toFilePath(),
          'suggestedName': suggestedName,
        },
      );
      return value == null ? null : Uri.parse(value);
    } on PlatformException catch (error) {
      throw BackupFailure(
        kind: BackupFailureKind.destinationUnavailable,
        code: error.code,
      );
    }
  }

  @override
  Future<Uri?> selectArchive() async {
    if (!Platform.isAndroid) {
      throw const BackupFailure(
        kind: BackupFailureKind.destinationUnavailable,
        code: 'backup_source_unsupported',
      );
    }
    try {
      final value = await _channel.invokeMethod<String>('selectArchive');
      return value == null ? null : Uri.file(value);
    } on PlatformException catch (error) {
      throw BackupFailure(
        kind: BackupFailureKind.destinationUnavailable,
        code: error.code,
      );
    }
  }

  @override
  Future<void> discardImportedArchive(Uri archive) async {
    if (!archive.isScheme('file')) {
      return;
    }
    final file = File(archive.toFilePath());
    if (await file.exists()) {
      await file.delete();
    }
  }

  @override
  Future<void> clearImportedArchives() async {
    final temporary = await getTemporaryDirectory();
    final directory = Directory(
      path.join(temporary.path, 'patram_backup_import_v1'),
    );
    if (await directory.exists()) {
      await directory.delete(recursive: true);
    }
  }
}
