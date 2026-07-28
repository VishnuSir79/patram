import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final secureStorageProvider = Provider<SecureStorage>((ref) {
  return Platform.isAndroid ? PlatformSecureStorage() : VolatileSecureStorage();
});

final class SecureFile {
  const SecureFile({required this.assetId, required this.uri});

  final String assetId;
  final Uri uri;
}

abstract interface class SecureStorage {
  Future<SecureFile> protectFile({
    required Uri source,
    required String assetId,
    bool deleteSource = true,
  });

  Future<SecureFile> materializeFile(String assetId);

  String? assetIdFor(Uri materializedUri);

  Future<Map<String, Object?>?> readJson(String recordId);

  Future<void> writeJson(String recordId, Map<String, Object?> value);

  Future<void> deleteAsset(String assetId);

  Future<void> deleteRecord(String recordId);

  Future<void> clearDecryptedFiles();

  Future<void> eraseAll();
}

final class VolatileSecureStorage implements SecureStorage {
  final Map<String, Map<String, Object?>> _records = {};
  final Map<String, Uri> _assets = {};
  final Map<Uri, String> _assetIds = {};

  @override
  Future<void> clearDecryptedFiles() async {}

  @override
  Future<void> deleteAsset(String assetId) async {
    final uri = _assets.remove(assetId);
    if (uri != null) {
      _assetIds.remove(uri);
    }
  }

  @override
  Future<void> deleteRecord(String recordId) async {
    _records.remove(recordId);
  }

  @override
  Future<void> eraseAll() async {
    _records.clear();
    _assets.clear();
    _assetIds.clear();
  }

  @override
  String? assetIdFor(Uri materializedUri) => _assetIds[materializedUri];

  @override
  Future<SecureFile> materializeFile(String assetId) async {
    final uri = _assets[assetId];
    if (uri == null) {
      throw StateError('The volatile secure asset is unavailable.');
    }
    return SecureFile(assetId: assetId, uri: uri);
  }

  @override
  Future<SecureFile> protectFile({
    required Uri source,
    required String assetId,
    bool deleteSource = true,
  }) async {
    _assets[assetId] = source;
    _assetIds[source] = assetId;
    return SecureFile(assetId: assetId, uri: source);
  }

  @override
  Future<Map<String, Object?>?> readJson(String recordId) async {
    final value = _records[recordId];
    return value == null
        ? null
        : jsonDecode(jsonEncode(value)) as Map<String, Object?>;
  }

  @override
  Future<void> writeJson(String recordId, Map<String, Object?> value) async {
    _records[recordId] = jsonDecode(jsonEncode(value)) as Map<String, Object?>;
  }
}

final class PlatformSecureStorage implements SecureStorage {
  static const _channel = MethodChannel('in.patram.app/secure_storage');

  final Map<String, String> _assetIdsByPath = {};
  Future<void> _writeTail = Future<void>.value();

  @override
  Future<SecureFile> protectFile({
    required Uri source,
    required String assetId,
    bool deleteSource = true,
  }) async {
    _validateIdentity(assetId);
    if (!source.isScheme('file')) {
      throw ArgumentError.value(source, 'source', 'A local file is required.');
    }
    final output = await _channel
        .invokeMethod<String>('protectFile', <String, Object?>{
          'sourcePath': source.toFilePath(),
          'assetId': assetId,
          'deleteSource': deleteSource,
        });
    if (output == null || output.isEmpty) {
      throw StateError('Encrypted file storage returned no materialized path.');
    }
    return _remember(assetId, Uri.file(output));
  }

  @override
  Future<SecureFile> materializeFile(String assetId) async {
    _validateIdentity(assetId);
    final output = await _channel.invokeMethod<String>(
      'materializeFile',
      <String, Object?>{'assetId': assetId},
    );
    if (output == null || output.isEmpty) {
      throw StateError('Encrypted file storage returned no materialized path.');
    }
    return _remember(assetId, Uri.file(output));
  }

  @override
  String? assetIdFor(Uri materializedUri) {
    if (!materializedUri.isScheme('file')) {
      return null;
    }
    return _assetIdsByPath[materializedUri.toFilePath()];
  }

  @override
  Future<Map<String, Object?>?> readJson(String recordId) async {
    _validateIdentity(recordId);
    final value = await _channel.invokeMethod<String>(
      'readRecord',
      <String, Object?>{'recordId': recordId},
    );
    if (value == null) {
      return null;
    }
    final decoded = jsonDecode(value);
    if (decoded is! Map<String, Object?>) {
      throw const FormatException('Encrypted record is not a JSON object.');
    }
    return decoded;
  }

  @override
  Future<void> writeJson(String recordId, Map<String, Object?> value) {
    _validateIdentity(recordId);
    final encoded = jsonEncode(value);
    return _exclusive(() async {
      await _channel.invokeMethod<bool>('writeRecord', <String, Object?>{
        'recordId': recordId,
        'value': encoded,
      });
    });
  }

  @override
  Future<void> deleteAsset(String assetId) async {
    _validateIdentity(assetId);
    await _channel.invokeMethod<bool>('deleteAsset', <String, Object?>{
      'assetId': assetId,
    });
    _assetIdsByPath.removeWhere((_, value) => value == assetId);
  }

  @override
  Future<void> deleteRecord(String recordId) async {
    _validateIdentity(recordId);
    await _channel.invokeMethod<bool>('deleteRecord', <String, Object?>{
      'recordId': recordId,
    });
  }

  @override
  Future<void> clearDecryptedFiles() async {
    await _channel.invokeMethod<bool>('clearDecryptedFiles');
    _assetIdsByPath.clear();
  }

  @override
  Future<void> eraseAll() async {
    await _channel.invokeMethod<bool>('eraseAll');
    _assetIdsByPath.clear();
  }

  SecureFile _remember(String assetId, Uri uri) {
    _assetIdsByPath[uri.toFilePath()] = assetId;
    return SecureFile(assetId: assetId, uri: uri);
  }

  void _validateIdentity(String value) {
    if (value.isEmpty ||
        value.length > 240 ||
        value.contains('..') ||
        !RegExp(r'^[A-Za-z0-9_./-]+$').hasMatch(value)) {
      throw ArgumentError.value(value, 'identity', 'Unsafe identity.');
    }
  }

  Future<void> _exclusive(Future<void> Function() action) {
    final completer = Completer<void>();
    _writeTail = _writeTail.catchError((_) {}).then((_) async {
      try {
        await action();
        completer.complete();
      } on Object catch (error, stackTrace) {
        completer.completeError(error, stackTrace);
      }
    });
    return completer.future;
  }
}
