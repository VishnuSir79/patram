import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:patram/core/security/secure_storage.dart';

final class OcrEditorFileDataSource {
  const OcrEditorFileDataSource(this._storage);

  final SecureStorage _storage;

  Future<Map<String, Object?>?> read(String sessionId) async {
    _validate(sessionId);
    final encrypted = await _storage.readJson(_recordId(sessionId));
    if (encrypted != null) {
      return encrypted;
    }
    final file = await _file(sessionId);
    if (!await file.exists()) {
      return null;
    }
    final decoded = jsonDecode(await file.readAsString());
    if (decoded is! Map<String, Object?>) {
      throw const FormatException('OCR edit file is not an object.');
    }
    await _storage.writeJson(_recordId(sessionId), decoded);
    await file.delete();
    for (final suffix in const ['.writing', '.backup']) {
      final stale = File('${file.path}$suffix');
      if (await stale.exists()) {
        await stale.delete();
      }
    }
    return decoded;
  }

  Future<void> write(String sessionId, Map<String, Object?> value) async {
    _validate(sessionId);
    await _storage.writeJson(_recordId(sessionId), value);
  }

  Future<void> migrateAll() async {
    final root = await getApplicationSupportDirectory();
    final directory = Directory(
      '${root.path}${Platform.pathSeparator}ocr_edits',
    );
    if (!await directory.exists()) {
      return;
    }
    final legacyFiles = <String, List<File>>{};
    await for (final entry in directory.list(followLinks: false)) {
      if (entry is! File) {
        continue;
      }
      final name = entry.uri.pathSegments.last;
      final sessionId = _legacySessionId(name);
      if (sessionId == null) {
        continue;
      }
      _validate(sessionId);
      legacyFiles.putIfAbsent(sessionId, () => []).add(entry);
    }
    for (final entry in legacyFiles.entries) {
      final sessionId = entry.key;
      var secured = await _storage.readJson(_recordId(sessionId)) != null;
      if (!secured) {
        final candidates = List<File>.of(entry.value)
          ..sort((left, right) {
            return _legacyPriority(
              left.path,
            ).compareTo(_legacyPriority(right.path));
          });
        for (final candidate in candidates) {
          try {
            final decoded = jsonDecode(await candidate.readAsString());
            if (decoded is Map<String, Object?>) {
              await _storage.writeJson(_recordId(sessionId), decoded);
              secured = true;
              break;
            }
          } on FormatException {
            continue;
          }
        }
      }
      if (!secured) {
        await _storage.writeJson('ocr/quarantine/$sessionId', {
          'schemaVersion': 1,
          'reason': 'legacy_ocr_edit_invalid',
          'files': [
            for (final file in entry.value)
              {
                'name': file.uri.pathSegments.last,
                'bytes': base64Encode(await file.readAsBytes()),
              },
          ],
        });
      }
      for (final file in entry.value) {
        await file.delete();
      }
    }
    if (await directory.exists() &&
        await directory.list(followLinks: false).isEmpty) {
      await directory.delete();
    }
  }

  Future<File> _file(String sessionId) async {
    _validate(sessionId);
    final root = await getApplicationSupportDirectory();
    return File(
      '${root.path}${Platform.pathSeparator}ocr_edits'
      '${Platform.pathSeparator}$sessionId.json',
    );
  }

  String _recordId(String sessionId) => 'ocr/editor/$sessionId';

  String? _legacySessionId(String name) {
    for (final suffix in const ['.json', '.json.backup', '.json.writing']) {
      if (name.endsWith(suffix)) {
        return name.substring(0, name.length - suffix.length);
      }
    }
    return null;
  }

  int _legacyPriority(String value) {
    if (value.endsWith('.json')) {
      return 0;
    }
    return value.endsWith('.json.backup') ? 1 : 2;
  }

  void _validate(String sessionId) {
    if (!RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(sessionId)) {
      throw ArgumentError.value(sessionId, 'sessionId', 'Unsafe identity.');
    }
  }
}
