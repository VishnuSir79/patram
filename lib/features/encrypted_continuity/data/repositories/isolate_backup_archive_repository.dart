import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:patram/features/document_session/domain/entities/session_image.dart';
import 'package:patram/features/encrypted_continuity/domain/entities/backup_archive.dart';
import 'package:patram/features/encrypted_continuity/domain/entities/backup_failure.dart';
import 'package:patram/features/encrypted_continuity/domain/repositories/backup_archive_repository.dart';
import 'package:patram/features/library/domain/entities/library_document.dart';

final class BackupArchiveCryptographyConfig {
  const BackupArchiveCryptographyConfig({
    this.memoryKibibytes = 65536,
    this.iterations = 3,
    this.parallelism = 1,
    this.minimumAcceptedMemoryKibibytes = 65536,
  });

  final int memoryKibibytes;
  final int iterations;
  final int parallelism;
  final int minimumAcceptedMemoryKibibytes;
}

final class IsolateBackupArchiveRepository implements BackupArchiveRepository {
  IsolateBackupArchiveRepository({
    this.config = const BackupArchiveCryptographyConfig(),
    Future<Directory> Function()? temporaryDirectory,
  }) : _temporaryDirectory = temporaryDirectory ?? getTemporaryDirectory;

  final BackupArchiveCryptographyConfig config;
  final Future<Directory> Function() _temporaryDirectory;

  @override
  BackupJob<BackupArchiveOutput> create({
    required BackupCollection collection,
    required String passphrase,
  }) {
    return _IsolateBackupJob<BackupArchiveOutput>(
      prepare: () async {
        final root = await _operationRoot();
        final file = File(
          path.join(
            root.path,
            'create-${DateTime.now().microsecondsSinceEpoch}.ptrb.part',
          ),
        );
        final encoded = await _encodeCollection(collection);
        return _JobRequest(
          worker: _createArchiveWorker,
          payload: <String, Object?>{
            'outputPath': file.path,
            'passphrase': passphrase,
            'manifest': encoded.manifest,
            'assets': encoded.assets,
            'memory': config.memoryKibibytes,
            'iterations': config.iterations,
            'parallelism': config.parallelism,
          },
          cleanupPath: file.path,
          cleanupIsDirectory: false,
          decode: (message) {
            final summary = _decodeSummary(
              message['summary']! as Map<Object?, Object?>,
            );
            return BackupArchiveOutput(
              file: Uri.file(message['path']! as String),
              summary: summary,
            );
          },
        );
      },
    );
  }

  @override
  BackupJob<BackupRestoreOutput> restore({
    required Uri archive,
    required String passphrase,
  }) {
    return _IsolateBackupJob<BackupRestoreOutput>(
      prepare: () async {
        if (!archive.isScheme('file')) {
          throw const BackupFailure(
            kind: BackupFailureKind.invalidArchive,
            code: 'backup_archive_not_local',
          );
        }
        final root = await _operationRoot();
        final staging = Directory(
          path.join(
            root.path,
            'restore-${DateTime.now().microsecondsSinceEpoch}',
          ),
        );
        return _JobRequest(
          worker: _restoreArchiveWorker,
          payload: <String, Object?>{
            'archivePath': archive.toFilePath(),
            'stagingPath': staging.path,
            'passphrase': passphrase,
            'minimumMemory': config.minimumAcceptedMemoryKibibytes,
          },
          cleanupPath: staging.path,
          cleanupIsDirectory: true,
          decode: (message) {
            final manifest = message['manifest']! as Map<Object?, Object?>;
            final documents = _decodeDocuments(
              manifest,
              message['assetPaths']! as Map<Object?, Object?>,
            );
            final fingerprint = manifest['collectionFingerprint']! as String;
            return BackupRestoreOutput(
              collection: BackupCollection(
                documents: documents,
                fingerprint: fingerprint,
              ),
              stagingDirectory: Uri.directory(
                message['stagingPath']! as String,
              ),
              summary: _decodeSummary(
                message['summary']! as Map<Object?, Object?>,
              ),
            );
          },
        );
      },
    );
  }

  @override
  Future<void> discard(Uri uri) async {
    if (!uri.isScheme('file')) {
      return;
    }
    final root = await _operationRoot();
    final target = path.canonicalize(uri.toFilePath());
    final resolvedRoot = path.canonicalize(root.path);
    if (!path.isWithin(resolvedRoot, target)) {
      throw StateError('Refusing to discard an unsafe backup path.');
    }
    final type = FileSystemEntity.typeSync(target, followLinks: false);
    if (type == FileSystemEntityType.directory) {
      await Directory(target).delete(recursive: true);
    } else if (type == FileSystemEntityType.file) {
      await File(target).delete();
    }
  }

  @override
  Future<void> clearTemporary() async {
    final root = await _operationRoot();
    if (await root.exists()) {
      await root.delete(recursive: true);
    }
  }

  Future<Directory> _operationRoot() async {
    final temporary = await _temporaryDirectory();
    final root = Directory(path.join(temporary.path, 'patram_backup_v1'));
    await root.create(recursive: true);
    return root;
  }
}

final class _EncodedCollection {
  const _EncodedCollection({required this.manifest, required this.assets});

  final Map<String, Object?> manifest;
  final List<Map<String, Object?>> assets;
}

Future<_EncodedCollection> _encodeCollection(
  BackupCollection collection,
) async {
  final assets = <Map<String, Object?>>[];
  final assetIdByPath = <String, String>{};

  Future<String> assetIdFor(Uri uri) async {
    if (!uri.isScheme('file')) {
      throw const BackupFailure(
        kind: BackupFailureKind.collectionUnavailable,
        code: 'backup_collection_asset_not_local',
      );
    }
    final filePath = uri.toFilePath();
    final existing = assetIdByPath[filePath];
    if (existing != null) {
      return existing;
    }
    final file = File(filePath);
    if (!await file.exists()) {
      throw const BackupFailure(
        kind: BackupFailureKind.collectionUnavailable,
        code: 'backup_collection_asset_missing',
      );
    }
    final id = 'asset_${assetIdByPath.length}';
    assetIdByPath[filePath] = id;
    assets.add(<String, Object?>{
      'id': id,
      'path': filePath,
      'length': await file.length(),
    });
    return id;
  }

  final documents = <Map<String, Object?>>[];
  for (final document in collection.documents) {
    final pages = <Map<String, Object?>>[];
    for (final page in document.pages) {
      pages.add(<String, Object?>{
        'id': page.pageId,
        'index': page.pageIndex,
        'originalAssetId': await assetIdFor(page.originalImage.uri),
        'originalWidth': page.originalImage.width,
        'originalHeight': page.originalImage.height,
        'approvedAssetId': await assetIdFor(page.approvedImage.uri),
        'approvedWidth': page.approvedImage.width,
        'approvedHeight': page.approvedImage.height,
        'rotation': page.rotationQuarterTurns,
        'ocrText': page.ocrText,
      });
    }
    documents.add(<String, Object?>{
      'id': document.documentId,
      'title': document.title,
      'createdAt': document.createdAt.toUtc().toIso8601String(),
      'updatedAt': document.updatedAt.toUtc().toIso8601String(),
      'lastOpenedAt': document.lastOpenedAt?.toUtc().toIso8601String(),
      'favorite': document.isFavorite,
      'trashedAt': document.trashedAt?.toUtc().toIso8601String(),
      'tags': document.tags,
      'pages': pages,
    });
  }
  final manifestAssets = assets
      .map(
        (asset) => <String, Object?>{
          'id': asset['id'],
          'length': asset['length'],
        },
      )
      .toList(growable: false);
  return _EncodedCollection(
    manifest: <String, Object?>{
      'schemaVersion': 1,
      'createdAt': DateTime.now().toUtc().toIso8601String(),
      'collectionFingerprint': collection.fingerprint,
      'documents': documents,
      'assets': manifestAssets,
    },
    assets: assets,
  );
}

List<LibraryDocument> _decodeDocuments(
  Map<Object?, Object?> manifest,
  Map<Object?, Object?> assetPaths,
) {
  final rawDocuments = manifest['documents'];
  if (rawDocuments is! List<Object?>) {
    throw const BackupFailure(
      kind: BackupFailureKind.invalidArchive,
      code: 'backup_manifest_documents_invalid',
    );
  }
  return rawDocuments
      .map((rawDocument) {
        final document = rawDocument! as Map<Object?, Object?>;
        final rawPages = document['pages']! as List<Object?>;
        final pages = rawPages
            .map((rawPage) {
              final page = rawPage! as Map<Object?, Object?>;
              final originalId = page['originalAssetId']! as String;
              final approvedId = page['approvedAssetId']! as String;
              return LibraryDocumentPage(
                pageId: page['id']! as String,
                pageIndex: page['index']! as int,
                originalImage: SessionImageReference(
                  uri: Uri.file(assetPaths[originalId]! as String),
                  width: page['originalWidth']! as int,
                  height: page['originalHeight']! as int,
                ),
                approvedImage: SessionImageReference(
                  uri: Uri.file(assetPaths[approvedId]! as String),
                  width: page['approvedWidth']! as int,
                  height: page['approvedHeight']! as int,
                ),
                rotationQuarterTurns: page['rotation']! as int,
                ocrText: page['ocrText']! as String,
              );
            })
            .toList(growable: false);
        return LibraryDocument(
          documentId: document['id']! as String,
          title: document['title']! as String,
          createdAt: DateTime.parse(document['createdAt']! as String),
          updatedAt: DateTime.parse(document['updatedAt']! as String),
          lastOpenedAt: document['lastOpenedAt'] == null
              ? null
              : DateTime.parse(document['lastOpenedAt']! as String),
          isFavorite: document['favorite']! as bool,
          trashedAt: document['trashedAt'] == null
              ? null
              : DateTime.parse(document['trashedAt']! as String),
          tags: (document['tags']! as List<Object?>).cast<String>(),
          pages: pages,
        );
      })
      .toList(growable: false);
}

BackupArchiveSummary _decodeSummary(Map<Object?, Object?> value) {
  return BackupArchiveSummary(
    formatVersion: value['formatVersion']! as int,
    createdAt: DateTime.parse(value['createdAt']! as String),
    documentCount: value['documentCount']! as int,
    pageCount: value['pageCount']! as int,
    plaintextBytes: value['plaintextBytes']! as int,
    collectionFingerprint: value['collectionFingerprint']! as String,
  );
}

typedef _WorkerEntrypoint = Future<void> Function(List<Object?> message);

final class _JobRequest<T> {
  const _JobRequest({
    required this.worker,
    required this.payload,
    required this.cleanupPath,
    required this.cleanupIsDirectory,
    required this.decode,
  });

  final _WorkerEntrypoint worker;
  final Map<String, Object?> payload;
  final String cleanupPath;
  final bool cleanupIsDirectory;
  final T Function(Map<Object?, Object?> message) decode;
}

final class _IsolateBackupJob<T> implements BackupJob<T> {
  _IsolateBackupJob({required this._prepare}) {
    unawaited(_start());
  }

  final Future<_JobRequest<T>> Function() _prepare;
  final _progress = StreamController<BackupProgress>.broadcast();
  final _result = Completer<T>();
  ReceivePort? _receivePort;
  Isolate? _isolate;
  _JobRequest<T>? _request;
  var _cancelled = false;

  @override
  Stream<BackupProgress> get progress => _progress.stream;

  @override
  Future<T> get result => _result.future;

  Future<void> _start() async {
    try {
      final request = await _prepare();
      _request = request;
      if (_cancelled) {
        await _cleanup(request);
        _completeCancelled();
        return;
      }
      final receivePort = ReceivePort();
      _receivePort = receivePort;
      receivePort.listen(_handleMessage);
      _isolate = await Isolate.spawn<List<Object?>>(request.worker, <Object?>[
        receivePort.sendPort,
        request.payload,
      ], debugName: 'patram_encrypted_continuity');
      if (_cancelled) {
        await cancel();
      }
    } on BackupFailure catch (failure, stackTrace) {
      _completeError(failure, stackTrace);
    } on Object catch (error, stackTrace) {
      _completeError(
        const BackupFailure(
          kind: BackupFailureKind.unknown,
          code: 'backup_job_start_failed',
        ),
        stackTrace,
      );
    }
  }

  void _handleMessage(Object? raw) {
    if (raw is! Map<Object?, Object?> || _cancelled) {
      return;
    }
    switch (raw['type']) {
      case 'progress':
        _progress.add(
          BackupProgress(
            phase: BackupOperationPhase.values.byName(raw['phase']! as String),
            completedBytes: raw['completed']! as int,
            totalBytes: raw['total']! as int,
          ),
        );
      case 'success':
        try {
          _result.complete(_request!.decode(raw));
        } on Object catch (error, stackTrace) {
          _result.completeError(error, stackTrace);
        }
        _finish();
      case 'error':
        _completeError(_failureFromCode(raw['code']! as String));
    }
  }

  @override
  Future<void> cancel() async {
    if (_cancelled || _result.isCompleted) {
      return;
    }
    _cancelled = true;
    _isolate?.kill(priority: Isolate.immediate);
    final request = _request;
    if (request != null) {
      await _cleanup(request);
    }
    _completeCancelled();
  }

  Future<void> _cleanup(_JobRequest<T> request) async {
    try {
      if (request.cleanupIsDirectory) {
        final directory = Directory(request.cleanupPath);
        if (await directory.exists()) {
          await directory.delete(recursive: true);
        }
      } else {
        final file = File(request.cleanupPath);
        if (await file.exists()) {
          await file.delete();
        }
      }
    } on FileSystemException {
      return;
    }
  }

  void _completeCancelled() {
    _completeError(
      const BackupFailure(
        kind: BackupFailureKind.cancelled,
        code: 'backup_cancelled',
      ),
    );
  }

  void _completeError(Object error, [StackTrace? stackTrace]) {
    if (!_result.isCompleted) {
      _result.completeError(error, stackTrace ?? StackTrace.current);
    }
    _finish();
  }

  void _finish() {
    _isolate?.kill(priority: Isolate.immediate);
    _isolate = null;
    _receivePort?.close();
    _receivePort = null;
    unawaited(_progress.close());
  }
}

BackupFailure _failureFromCode(String code) {
  final kind = switch (code) {
    'backup_cancelled' => BackupFailureKind.cancelled,
    'backup_wrong_passphrase_or_tampered' =>
      BackupFailureKind.wrongPassphraseOrTampered,
    'backup_unsupported_version' => BackupFailureKind.unsupportedVersion,
    'backup_destination_unavailable' =>
      BackupFailureKind.destinationUnavailable,
    'backup_insufficient_storage' => BackupFailureKind.insufficientStorage,
    'backup_collection_unavailable' => BackupFailureKind.collectionUnavailable,
    _ when code.startsWith('backup_invalid') =>
      BackupFailureKind.invalidArchive,
    _ => BackupFailureKind.unknown,
  };
  return BackupFailure(kind: kind, code: code);
}

const _archiveMagic = <int>[0x50, 0x54, 0x52, 0x4d, 0x42, 0x4b, 0x50, 0x31];
const _formatVersion = 1;
const _macLength = 16;
const _maximumHeaderBytes = 64 * 1024;
const _maximumManifestBytes = 64 * 1024 * 1024;
const _streamChunkSize = 1024 * 1024;

Future<void> _createArchiveWorker(List<Object?> message) async {
  final sendPort = message[0]! as SendPort;
  final request = message[1]! as Map<Object?, Object?>;
  final output = File(request['outputPath']! as String);
  try {
    final manifest = (request['manifest']! as Map<Object?, Object?>).map(
      (key, value) => MapEntry(key! as String, value),
    );
    final assets = (request['assets']! as List<Object?>)
        .map((value) => value! as Map<Object?, Object?>)
        .toList(growable: false);
    final manifestBytes = Uint8List.fromList(utf8.encode(jsonEncode(manifest)));
    final plaintextBytes = _plaintextLength(manifestBytes, assets);
    final random = Random.secure();
    final salt = Uint8List.fromList(
      List<int>.generate(16, (_) => random.nextInt(256)),
    );
    final nonce = Uint8List.fromList(
      List<int>.generate(12, (_) => random.nextInt(256)),
    );
    final header = <String, Object?>{
      'formatVersion': _formatVersion,
      'cipher': 'AES-256-GCM',
      'kdf': 'Argon2id',
      'argonVersion': 19,
      'memory': request['memory'],
      'iterations': request['iterations'],
      'parallelism': request['parallelism'],
      'salt': base64Encode(salt),
      'nonce': base64Encode(nonce),
      'plaintextBytes': plaintextBytes,
      'macBytes': _macLength,
    };
    final headerBytes = Uint8List.fromList(utf8.encode(jsonEncode(header)));
    final prefix = BytesBuilder(copy: false)
      ..add(_archiveMagic)
      ..add(_uint32(headerBytes.length))
      ..add(headerBytes);
    await output.parent.create(recursive: true);
    await output.writeAsBytes(prefix.takeBytes(), flush: true);

    sendPort.send(<String, Object?>{
      'type': 'progress',
      'phase': BackupOperationPhase.derivingKey.name,
      'completed': 0,
      'total': plaintextBytes,
    });
    final key = await _deriveKey(
      passphrase: request['passphrase']! as String,
      salt: salt,
      memory: request['memory']! as int,
      iterations: request['iterations']! as int,
      parallelism: request['parallelism']! as int,
    );
    final cipher = AesGcm.with256bits();
    Mac? mac;
    final sink = output.openWrite(mode: FileMode.append);
    try {
      final encrypted = cipher.encryptStream(
        _plaintextStream(
          manifestBytes: manifestBytes,
          assets: assets,
          totalBytes: plaintextBytes,
          sendPort: sendPort,
        ),
        secretKey: key,
        nonce: nonce,
        aad: <int>[..._archiveMagic, ...headerBytes],
        onMac: (value) => mac = value,
      );
      await sink.addStream(encrypted);
      final authentication = mac;
      if (authentication == null || authentication.bytes.length != _macLength) {
        throw StateError('Archive authentication was not produced.');
      }
      sink.add(authentication.bytes);
      await sink.flush();
    } finally {
      await sink.close();
    }
    final documents = manifest['documents']! as List<Object?>;
    final pageCount = documents.fold<int>(
      0,
      (total, raw) =>
          total +
          ((raw! as Map<Object?, Object?>)['pages']! as List<Object?>).length,
    );
    sendPort.send(<String, Object?>{
      'type': 'success',
      'path': output.path,
      'summary': <String, Object?>{
        'formatVersion': _formatVersion,
        'createdAt': manifest['createdAt'],
        'documentCount': documents.length,
        'pageCount': pageCount,
        'plaintextBytes': plaintextBytes,
        'collectionFingerprint': manifest['collectionFingerprint'],
      },
    });
  } on FileSystemException catch (error) {
    if (await output.exists()) {
      await output.delete();
    }
    sendPort.send(<String, Object?>{
      'type': 'error',
      'code': _isStorageError(error)
          ? 'backup_insufficient_storage'
          : 'backup_destination_unavailable',
    });
  } on Object {
    if (await output.exists()) {
      await output.delete();
    }
    sendPort.send(<String, Object?>{
      'type': 'error',
      'code': 'backup_create_failed',
    });
  }
}

int _plaintextLength(
  Uint8List manifestBytes,
  List<Map<Object?, Object?>> assets,
) {
  var total = 4 + manifestBytes.length;
  for (final asset in assets) {
    final idBytes = utf8.encode(asset['id']! as String);
    total += 4 + idBytes.length + 8 + (asset['length']! as int);
  }
  return total;
}

Stream<List<int>> _plaintextStream({
  required Uint8List manifestBytes,
  required List<Map<Object?, Object?>> assets,
  required int totalBytes,
  required SendPort sendPort,
}) async* {
  var completed = 0;

  List<int> account(List<int> bytes) {
    completed += bytes.length;
    sendPort.send(<String, Object?>{
      'type': 'progress',
      'phase': BackupOperationPhase.encrypting.name,
      'completed': completed,
      'total': totalBytes,
    });
    return bytes;
  }

  yield account(_uint32(manifestBytes.length));
  yield account(manifestBytes);
  for (final asset in assets) {
    final idBytes = utf8.encode(asset['id']! as String);
    yield account(_uint32(idBytes.length));
    yield account(idBytes);
    yield account(_uint64(asset['length']! as int));
    await for (final chunk in File(asset['path']! as String).openRead()) {
      yield account(chunk);
    }
  }
}

Future<void> _restoreArchiveWorker(List<Object?> message) async {
  final sendPort = message[0]! as SendPort;
  final request = message[1]! as Map<Object?, Object?>;
  final archive = File(request['archivePath']! as String);
  final staging = Directory(request['stagingPath']! as String);
  try {
    final archiveLength = await archive.length();
    final input = await archive.open();
    late final Uint8List headerBytes;
    late final Map<String, Object?> header;
    late final int cipherStart;
    try {
      final magic = await input.read(_archiveMagic.length);
      if (!_constantTimeEquals(magic, _archiveMagic)) {
        throw const BackupFailure(
          kind: BackupFailureKind.invalidArchive,
          code: 'backup_invalid_magic',
        );
      }
      final headerLength = _decodeUint32(await input.read(4));
      if (headerLength <= 0 || headerLength > _maximumHeaderBytes) {
        throw const BackupFailure(
          kind: BackupFailureKind.invalidArchive,
          code: 'backup_invalid_header_length',
        );
      }
      headerBytes = await input.read(headerLength);
      if (headerBytes.length != headerLength) {
        throw const BackupFailure(
          kind: BackupFailureKind.invalidArchive,
          code: 'backup_invalid_header',
        );
      }
      final decoded = jsonDecode(utf8.decode(headerBytes));
      if (decoded is! Map<String, Object?>) {
        throw const BackupFailure(
          kind: BackupFailureKind.invalidArchive,
          code: 'backup_invalid_header',
        );
      }
      header = decoded;
      cipherStart = _archiveMagic.length + 4 + headerLength;
    } finally {
      await input.close();
    }
    _validateHeader(header, minimumMemory: request['minimumMemory']! as int);
    final plaintextBytes = header['plaintextBytes']! as int;
    final cipherEnd = cipherStart + plaintextBytes;
    if (cipherEnd + _macLength != archiveLength) {
      throw const BackupFailure(
        kind: BackupFailureKind.invalidArchive,
        code: 'backup_invalid_archive_length',
      );
    }
    final randomAccess = await archive.open();
    late final Uint8List macBytes;
    try {
      await randomAccess.setPosition(cipherEnd);
      macBytes = await randomAccess.read(_macLength);
    } finally {
      await randomAccess.close();
    }
    if (macBytes.length != _macLength) {
      throw const BackupFailure(
        kind: BackupFailureKind.invalidArchive,
        code: 'backup_invalid_authentication',
      );
    }
    sendPort.send(<String, Object?>{
      'type': 'progress',
      'phase': BackupOperationPhase.derivingKey.name,
      'completed': 0,
      'total': plaintextBytes,
    });
    final key = await _deriveKey(
      passphrase: request['passphrase']! as String,
      salt: base64Decode(header['salt']! as String),
      memory: header['memory']! as int,
      iterations: header['iterations']! as int,
      parallelism: header['parallelism']! as int,
    );
    var readCiphertext = 0;
    final encryptedStream = archive.openRead(cipherStart, cipherEnd).map((
      chunk,
    ) {
      readCiphertext += chunk.length;
      sendPort.send(<String, Object?>{
        'type': 'progress',
        'phase': BackupOperationPhase.verifying.name,
        'completed': readCiphertext,
        'total': plaintextBytes,
      });
      return chunk;
    });
    final clearStream = AesGcm.with256bits().decryptStream(
      encryptedStream,
      secretKey: key,
      nonce: base64Decode(header['nonce']! as String),
      mac: Mac(macBytes),
      aad: <int>[..._archiveMagic, ...headerBytes],
    );
    final reader = _StreamReader(clearStream);
    final manifestLength = _decodeUint32(await reader.readExact(4));
    if (manifestLength <= 0 || manifestLength > _maximumManifestBytes) {
      throw const BackupFailure(
        kind: BackupFailureKind.invalidArchive,
        code: 'backup_invalid_manifest_length',
      );
    }
    final decodedManifest = jsonDecode(
      utf8.decode(await reader.readExact(manifestLength)),
    );
    if (decodedManifest is! Map<String, Object?>) {
      throw const BackupFailure(
        kind: BackupFailureKind.invalidArchive,
        code: 'backup_invalid_manifest',
      );
    }
    _validateManifest(decodedManifest);
    await staging.create(recursive: true);
    final assetPaths = <String, String>{};
    final assets = decodedManifest['assets']! as List<Object?>;
    for (final (index, raw) in assets.indexed) {
      final expected = raw! as Map<String, Object?>;
      final idLength = _decodeUint32(await reader.readExact(4));
      if (idLength <= 0 || idLength > 256) {
        throw const BackupFailure(
          kind: BackupFailureKind.invalidArchive,
          code: 'backup_invalid_asset_identity',
        );
      }
      final id = utf8.decode(await reader.readExact(idLength));
      final length = _decodeUint64(await reader.readExact(8));
      if (id != expected['id'] || length != expected['length']) {
        throw const BackupFailure(
          kind: BackupFailureKind.invalidArchive,
          code: 'backup_invalid_asset_manifest',
        );
      }
      final output = File(path.join(staging.path, 'asset_$index.bin'));
      final sink = output.openWrite();
      try {
        var remaining = length;
        while (remaining > 0) {
          final size = min(remaining, _streamChunkSize);
          sink.add(await reader.readExact(size));
          remaining -= size;
        }
        await sink.flush();
      } finally {
        await sink.close();
      }
      assetPaths[id] = output.path;
    }
    await reader.ensureDone();
    final documents = decodedManifest['documents']! as List<Object?>;
    final pageCount = documents.fold<int>(
      0,
      (total, raw) =>
          total +
          ((raw! as Map<String, Object?>)['pages']! as List<Object?>).length,
    );
    sendPort.send(<String, Object?>{
      'type': 'success',
      'manifest': decodedManifest,
      'assetPaths': assetPaths,
      'stagingPath': staging.path,
      'summary': <String, Object?>{
        'formatVersion': _formatVersion,
        'createdAt': decodedManifest['createdAt'],
        'documentCount': documents.length,
        'pageCount': pageCount,
        'plaintextBytes': plaintextBytes,
        'collectionFingerprint': decodedManifest['collectionFingerprint'],
      },
    });
  } on SecretBoxAuthenticationError {
    if (await staging.exists()) {
      await staging.delete(recursive: true);
    }
    sendPort.send(<String, Object?>{
      'type': 'error',
      'code': 'backup_wrong_passphrase_or_tampered',
    });
  } on BackupFailure catch (failure) {
    if (await staging.exists()) {
      await staging.delete(recursive: true);
    }
    sendPort.send(<String, Object?>{'type': 'error', 'code': failure.code});
  } on FileSystemException catch (error) {
    if (await staging.exists()) {
      await staging.delete(recursive: true);
    }
    sendPort.send(<String, Object?>{
      'type': 'error',
      'code': _isStorageError(error)
          ? 'backup_insufficient_storage'
          : 'backup_invalid_archive_io',
    });
  } on Object {
    if (await staging.exists()) {
      await staging.delete(recursive: true);
    }
    sendPort.send(<String, Object?>{
      'type': 'error',
      'code': 'backup_invalid_archive',
    });
  }
}

Future<SecretKey> _deriveKey({
  required String passphrase,
  required List<int> salt,
  required int memory,
  required int iterations,
  required int parallelism,
}) async {
  final passphraseBytes = Uint8List.fromList(utf8.encode(passphrase));
  try {
    return await Argon2id(
      memory: memory,
      iterations: iterations,
      parallelism: parallelism,
      hashLength: 32,
    ).deriveKey(secretKey: SecretKey(passphraseBytes), nonce: salt);
  } finally {
    passphraseBytes.fillRange(0, passphraseBytes.length, 0);
  }
}

void _validateHeader(
  Map<String, Object?> header, {
  required int minimumMemory,
}) {
  if (header['formatVersion'] != _formatVersion) {
    throw const BackupFailure(
      kind: BackupFailureKind.unsupportedVersion,
      code: 'backup_unsupported_version',
    );
  }
  if (header['cipher'] != 'AES-256-GCM' ||
      header['kdf'] != 'Argon2id' ||
      header['argonVersion'] != 19 ||
      header['macBytes'] != _macLength) {
    throw const BackupFailure(
      kind: BackupFailureKind.invalidArchive,
      code: 'backup_invalid_crypto_header',
    );
  }
  final memory = header['memory'];
  final iterations = header['iterations'];
  final parallelism = header['parallelism'];
  final plaintextBytes = header['plaintextBytes'];
  if (memory is! int ||
      memory < minimumMemory ||
      memory > 131072 ||
      iterations is! int ||
      iterations < 2 ||
      iterations > 6 ||
      parallelism is! int ||
      parallelism < 1 ||
      parallelism > 4 ||
      plaintextBytes is! int ||
      plaintextBytes <= 0 ||
      plaintextBytes > 50 * 1024 * 1024 * 1024) {
    throw const BackupFailure(
      kind: BackupFailureKind.invalidArchive,
      code: 'backup_invalid_crypto_parameters',
    );
  }
  try {
    if (base64Decode(header['salt']! as String).length != 16 ||
        base64Decode(header['nonce']! as String).length != 12) {
      throw const FormatException();
    }
  } on Object {
    throw const BackupFailure(
      kind: BackupFailureKind.invalidArchive,
      code: 'backup_invalid_crypto_material',
    );
  }
}

void _validateManifest(Map<String, Object?> manifest) {
  if (manifest['schemaVersion'] != _formatVersion ||
      manifest['createdAt'] is! String ||
      manifest['collectionFingerprint'] is! String ||
      manifest['documents'] is! List<Object?> ||
      manifest['assets'] is! List<Object?>) {
    throw const BackupFailure(
      kind: BackupFailureKind.invalidArchive,
      code: 'backup_invalid_manifest',
    );
  }
  final assets = manifest['assets']! as List<Object?>;
  if (assets.length > 100000) {
    throw const BackupFailure(
      kind: BackupFailureKind.invalidArchive,
      code: 'backup_invalid_asset_count',
    );
  }
  final assetIds = <String>{};
  for (final raw in assets) {
    if (raw is! Map<String, Object?> ||
        raw['id'] is! String ||
        !RegExp(r'^asset_[0-9]+$').hasMatch(raw['id']! as String) ||
        raw['length'] is! int ||
        (raw['length']! as int) < 0 ||
        (raw['length']! as int) > 1024 * 1024 * 1024 ||
        !assetIds.add(raw['id']! as String)) {
      throw const BackupFailure(
        kind: BackupFailureKind.invalidArchive,
        code: 'backup_invalid_asset_manifest',
      );
    }
  }
  final documents = manifest['documents']! as List<Object?>;
  if (documents.length > 10000) {
    throw const BackupFailure(
      kind: BackupFailureKind.invalidArchive,
      code: 'backup_invalid_document_count',
    );
  }
  var pageCount = 0;
  final documentIds = <String>{};
  for (final raw in documents) {
    if (raw is! Map<String, Object?> ||
        raw['id'] is! String ||
        !RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(raw['id']! as String) ||
        !documentIds.add(raw['id']! as String) ||
        raw['title'] is! String ||
        raw['pages'] is! List<Object?>) {
      throw const BackupFailure(
        kind: BackupFailureKind.invalidArchive,
        code: 'backup_invalid_document_manifest',
      );
    }
    final pages = raw['pages']! as List<Object?>;
    if (pages.isEmpty) {
      throw const BackupFailure(
        kind: BackupFailureKind.invalidArchive,
        code: 'backup_invalid_document_manifest',
      );
    }
    pageCount += pages.length;
    for (final page in pages) {
      if (page is! Map<String, Object?> ||
          page['originalAssetId'] is! String ||
          page['approvedAssetId'] is! String ||
          !assetIds.contains(page['originalAssetId']) ||
          !assetIds.contains(page['approvedAssetId']) ||
          page['ocrText'] is! String) {
        throw const BackupFailure(
          kind: BackupFailureKind.invalidArchive,
          code: 'backup_invalid_page_manifest',
        );
      }
    }
  }
  if (pageCount > 50000) {
    throw const BackupFailure(
      kind: BackupFailureKind.invalidArchive,
      code: 'backup_invalid_page_count',
    );
  }
}

final class _StreamReader {
  _StreamReader(Stream<List<int>> stream) : _iterator = StreamIterator(stream);

  final StreamIterator<List<int>> _iterator;
  Uint8List _current = Uint8List(0);
  var _offset = 0;

  Future<Uint8List> readExact(int length) async {
    if (length < 0) {
      throw const BackupFailure(
        kind: BackupFailureKind.invalidArchive,
        code: 'backup_invalid_length',
      );
    }
    final output = Uint8List(length);
    var written = 0;
    while (written < length) {
      if (_offset >= _current.length) {
        if (!await _iterator.moveNext()) {
          throw const BackupFailure(
            kind: BackupFailureKind.invalidArchive,
            code: 'backup_invalid_truncated_archive',
          );
        }
        _current = Uint8List.fromList(_iterator.current);
        _offset = 0;
      }
      final count = min(length - written, _current.length - _offset);
      output.setRange(written, written + count, _current, _offset);
      written += count;
      _offset += count;
    }
    return output;
  }

  Future<void> ensureDone() async {
    if (_offset < _current.length || await _iterator.moveNext()) {
      throw const BackupFailure(
        kind: BackupFailureKind.invalidArchive,
        code: 'backup_invalid_trailing_data',
      );
    }
    await _iterator.cancel();
  }
}

Uint8List _uint32(int value) {
  return Uint8List(4)..buffer.asByteData().setUint32(0, value, Endian.big);
}

Uint8List _uint64(int value) {
  return Uint8List(8)..buffer.asByteData().setUint64(0, value, Endian.big);
}

int _decodeUint32(List<int> bytes) {
  if (bytes.length != 4) {
    throw const BackupFailure(
      kind: BackupFailureKind.invalidArchive,
      code: 'backup_invalid_integer',
    );
  }
  return Uint8List.fromList(bytes).buffer.asByteData().getUint32(0, Endian.big);
}

int _decodeUint64(List<int> bytes) {
  if (bytes.length != 8) {
    throw const BackupFailure(
      kind: BackupFailureKind.invalidArchive,
      code: 'backup_invalid_integer',
    );
  }
  return Uint8List.fromList(bytes).buffer.asByteData().getUint64(0, Endian.big);
}

bool _constantTimeEquals(List<int> left, List<int> right) {
  if (left.length != right.length) {
    return false;
  }
  var difference = 0;
  for (var index = 0; index < left.length; index++) {
    difference |= left[index] ^ right[index];
  }
  return difference == 0;
}

bool _isStorageError(FileSystemException error) {
  final code = error.osError?.errorCode;
  return code == 28 || code == 112;
}
