import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cryptography/cryptography.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:patram/core/security/secure_storage.dart';
import 'package:patram/features/document_session/domain/entities/session_image.dart';
import 'package:patram/features/encrypted_continuity/domain/entities/backup_archive.dart';
import 'package:patram/features/encrypted_continuity/domain/repositories/backup_collection_repository.dart';
import 'package:patram/features/library/domain/entities/library_document.dart';
import 'package:patram/features/library/domain/repositories/library_repository.dart';
import 'package:patram/features/library/domain/repositories/library_trash_repository.dart';

final class FileLibraryRepository
    implements
        LibraryRepository,
        LibraryTrashRepository,
        BackupCollectionRepository {
  FileLibraryRepository(this._storage);

  static const _indexRecordId = 'library/index_v2';
  static const _trashRetention = Duration(days: 30);

  final SecureStorage _storage;
  final Map<String, LibraryDocument> _documents = {};
  Future<void> _tail = Future<void>.value();
  Directory? _root;
  var _loaded = false;
  var _restoreSequence = 0;

  @override
  Future<BackupCollection> read() {
    return _exclusive(() async {
      await _ensureLoaded();
      final documents = _documents.values.toList(growable: false);
      return BackupCollection(
        documents: documents,
        fingerprint: await _fingerprint(documents),
      );
    });
  }

  @override
  Future<void> replace(BackupCollection collection) {
    return _exclusive(() async {
      await _ensureLoaded();
      _validateRestoredCollection(collection.documents);
      final prefix =
          'library_restore/${DateTime.now().microsecondsSinceEpoch}_${_restoreSequence++}';
      final restored = <String, LibraryDocument>{};
      final createdAssetIds = <String>[];
      try {
        for (final document in collection.documents) {
          final pages = <LibraryDocumentPage>[];
          for (final page in document.pages) {
            final pagePrefix = '$prefix/${document.documentId}/${page.pageId}';
            final originalId = '$pagePrefix/original';
            final original = await _storage.protectFile(
              source: page.originalImage.uri,
              assetId: originalId,
              deleteSource: false,
            );
            createdAssetIds.add(originalId);
            final approved = page.originalImage.uri == page.approvedImage.uri
                ? original
                : await _storage.protectFile(
                    source: page.approvedImage.uri,
                    assetId: '$pagePrefix/approved',
                    deleteSource: false,
                  );
            if (approved.assetId != original.assetId) {
              createdAssetIds.add(approved.assetId);
            }
            pages.add(
              LibraryDocumentPage(
                pageId: page.pageId,
                pageIndex: page.pageIndex,
                originalImage: SessionImageReference(
                  uri: original.uri,
                  width: page.originalImage.width,
                  height: page.originalImage.height,
                ),
                approvedImage: SessionImageReference(
                  uri: approved.uri,
                  width: page.approvedImage.width,
                  height: page.approvedImage.height,
                ),
                rotationQuarterTurns: page.rotationQuarterTurns,
                ocrText: page.ocrText,
              ),
            );
          }
          restored[document.documentId] = LibraryDocument(
            documentId: document.documentId,
            title: document.title,
            createdAt: document.createdAt,
            updatedAt: document.updatedAt,
            lastOpenedAt: document.lastOpenedAt,
            isFavorite: document.isFavorite,
            trashedAt: document.trashedAt,
            tags: document.tags,
            pages: pages,
          );
        }
      } on Object {
        for (final assetId in createdAssetIds) {
          await _storage.deleteAsset(assetId);
        }
        rethrow;
      }

      final previous = Map<String, LibraryDocument>.of(_documents);
      _documents
        ..clear()
        ..addAll(restored);
      try {
        await _writeIndex();
      } on Object {
        _documents
          ..clear()
          ..addAll(previous);
        for (final assetId in createdAssetIds) {
          await _storage.deleteAsset(assetId);
        }
        rethrow;
      }
      for (final document in previous.values) {
        try {
          await _deleteDocumentAssets(document);
        } on Object {
          // The new encrypted index is authoritative after its atomic commit.
          // Stale encrypted assets can be reclaimed by a later maintenance pass.
        }
      }
    });
  }

  @override
  Future<List<LibraryDocument>> readAll() {
    return _exclusive(() async {
      await _ensureLoaded();
      return List.unmodifiable(
        _documents.values.where((document) => !document.isTrashed),
      );
    });
  }

  @override
  Future<List<LibraryDocument>> readTrash() {
    return _exclusive(() async {
      await _ensureLoaded();
      return List.unmodifiable(
        _documents.values
            .where((document) => document.isTrashed)
            .toList(growable: false)
          ..sort((left, right) => right.trashedAt!.compareTo(left.trashedAt!)),
      );
    });
  }

  @override
  Future<LibraryDocument> create(LibraryDocumentDraft draft) {
    return _exclusive(() async {
      await _ensureLoaded();
      _validateId(draft.documentId);
      final title = draft.title.trim();
      if (title.isEmpty ||
          draft.pages.isEmpty ||
          _documents.containsKey(draft.documentId)) {
        throw ArgumentError(
          'The library document is invalid or already exists.',
        );
      }
      return _createUnlocked(draft, title);
    });
  }

  @override
  Future<LibraryDocument> save(LibraryDocumentDraft draft) {
    return _exclusive(() async {
      await _ensureLoaded();
      _validateId(draft.documentId);
      final title = draft.title.trim();
      if (title.isEmpty || draft.pages.isEmpty) {
        throw ArgumentError('The library document is invalid.');
      }
      final current = _documents[draft.documentId];
      if (current == null) {
        return _createUnlocked(draft, title);
      }

      final revision =
          '${draft.createdAt.toUtc().microsecondsSinceEpoch}_$_restoreSequence';
      _restoreSequence += 1;
      final createdPages = <LibraryDocumentPage>[];
      final createdAssetIds = <String>[];
      var committed = false;
      try {
        for (final entry in draft.pages.indexed) {
          final index = entry.$1;
          final input = entry.$2;
          final prefix =
              'library/${draft.documentId}/revision_$revision/${input.pageId}';
          final originalId = '$prefix/original';
          final original = await _storage.protectFile(
            source: input.originalImage.uri,
            assetId: originalId,
            deleteSource: false,
          );
          createdAssetIds.add(originalId);
          final approved = input.originalImage.uri == input.approvedImage.uri
              ? original
              : await _storage.protectFile(
                  source: input.approvedImage.uri,
                  assetId: '$prefix/approved',
                  deleteSource: false,
                );
          if (approved.assetId != original.assetId) {
            createdAssetIds.add(approved.assetId);
          }
          createdPages.add(
            LibraryDocumentPage(
              pageId: input.pageId,
              pageIndex: index,
              originalImage: SessionImageReference(
                uri: original.uri,
                width: input.originalImage.width,
                height: input.originalImage.height,
              ),
              approvedImage: SessionImageReference(
                uri: approved.uri,
                width: input.approvedImage.width,
                height: input.approvedImage.height,
              ),
              rotationQuarterTurns: input.rotationQuarterTurns,
              ocrText: input.ocrText,
            ),
          );
        }
        final updated = LibraryDocument(
          documentId: current.documentId,
          title: title,
          createdAt: current.createdAt,
          updatedAt: draft.createdAt.toUtc(),
          lastOpenedAt: current.lastOpenedAt,
          isFavorite: current.isFavorite,
          trashedAt: current.trashedAt,
          tags: draft.tags,
          pages: createdPages,
        );
        _documents[updated.documentId] = updated;
        try {
          await _writeIndex();
        } on Object {
          _documents[current.documentId] = current;
          rethrow;
        }
        committed = true;
        try {
          await _deleteDocumentAssets(current);
        } on Object {
          // The committed index is authoritative. Stale encrypted assets are
          // safer than deleting the newly committed document revision.
        }
        return updated;
      } on Object {
        if (!committed) {
          for (final assetId in createdAssetIds) {
            await _storage.deleteAsset(assetId);
          }
        }
        rethrow;
      }
    });
  }

  @override
  Future<LibraryDocument> rename(
    String documentId,
    String title,
    DateTime changedAt,
  ) {
    return _change(documentId, (document) {
      final normalized = title.trim();
      if (normalized.isEmpty || normalized.length > 100) {
        throw ArgumentError.value(title, 'title', 'Title is invalid.');
      }
      return document.copyWith(title: normalized, updatedAt: changedAt.toUtc());
    });
  }

  @override
  Future<LibraryDocument> setFavorite(
    String documentId,
    bool isFavorite,
    DateTime changedAt,
  ) {
    return _change(
      documentId,
      (document) => document.copyWith(
        isFavorite: isFavorite,
        updatedAt: changedAt.toUtc(),
      ),
    );
  }

  @override
  Future<LibraryDocument> markOpened(String documentId, DateTime openedAt) {
    return _change(
      documentId,
      (document) => document.copyWith(lastOpenedAt: openedAt.toUtc()),
    );
  }

  @override
  Future<LibraryDocument> duplicate(
    String documentId,
    String duplicateId,
    DateTime createdAt,
  ) async {
    final source = (await readAll()).firstWhere(
      (document) => document.documentId == documentId,
    );
    return create(
      LibraryDocumentDraft(
        documentId: duplicateId,
        title: '${source.title} copy',
        createdAt: createdAt,
        tags: source.tags,
        pages: source.pages
            .map((page) {
              return LibraryPageInput(
                pageId: page.pageId,
                originalImage: page.originalImage,
                approvedImage: page.approvedImage,
                rotationQuarterTurns: page.rotationQuarterTurns,
                ocrText: page.ocrText,
              );
            })
            .toList(growable: false),
      ),
    );
  }

  @override
  Future<void> delete(String documentId) {
    return _exclusive(() async {
      await _ensureLoaded();
      final current = _documents[documentId];
      if (current == null || current.isTrashed) {
        return;
      }
      _documents[documentId] = current.copyWith(
        trashedAt: DateTime.now().toUtc(),
        updatedAt: DateTime.now().toUtc(),
      );
      try {
        await _writeIndex();
      } on Object {
        _documents[documentId] = current;
        rethrow;
      }
    });
  }

  @override
  Future<LibraryDocument> restore(String documentId, DateTime restoredAt) {
    return _change(documentId, (document) {
      if (!document.isTrashed) {
        throw StateError('The document is not in Trash.');
      }
      return document.copyWith(
        updatedAt: restoredAt.toUtc(),
        clearTrashedAt: true,
      );
    });
  }

  @override
  Future<void> deletePermanently(String documentId) {
    return _exclusive(() async {
      await _ensureLoaded();
      final document = _documents[documentId];
      if (document == null || !document.isTrashed) {
        return;
      }
      _documents.remove(documentId);
      try {
        await _writeIndex();
      } on Object {
        _documents[documentId] = document;
        rethrow;
      }
      await _deleteDocumentAssets(document);
    });
  }

  @override
  Future<void> eraseLibrary() {
    return _exclusive(() async {
      await _ensureLoaded();
      final documents = _documents.values.toList(growable: false);
      _documents.clear();
      await _storage.deleteRecord(_indexRecordId);
      for (final document in documents) {
        await _deleteDocumentAssets(document);
      }
    });
  }

  Future<LibraryDocument> _createUnlocked(
    LibraryDocumentDraft draft,
    String title,
  ) async {
    final createdPages = <LibraryDocumentPage>[];
    final createdAssetIds = <String>[];
    try {
      for (final entry in draft.pages.indexed) {
        final index = entry.$1;
        final input = entry.$2;
        final prefix = 'library/${draft.documentId}/${input.pageId}';
        final originalId = '$prefix/original';
        final original = await _storage.protectFile(
          source: input.originalImage.uri,
          assetId: originalId,
          deleteSource: false,
        );
        createdAssetIds.add(originalId);
        final approved = input.originalImage.uri == input.approvedImage.uri
            ? original
            : await _storage.protectFile(
                source: input.approvedImage.uri,
                assetId: '$prefix/approved',
                deleteSource: false,
              );
        if (approved.assetId != original.assetId) {
          createdAssetIds.add(approved.assetId);
        }
        createdPages.add(
          LibraryDocumentPage(
            pageId: input.pageId,
            pageIndex: index,
            originalImage: SessionImageReference(
              uri: original.uri,
              width: input.originalImage.width,
              height: input.originalImage.height,
            ),
            approvedImage: SessionImageReference(
              uri: approved.uri,
              width: input.approvedImage.width,
              height: input.approvedImage.height,
            ),
            rotationQuarterTurns: input.rotationQuarterTurns,
            ocrText: input.ocrText,
          ),
        );
      }
      final document = LibraryDocument(
        documentId: draft.documentId,
        title: title,
        createdAt: draft.createdAt.toUtc(),
        updatedAt: draft.createdAt.toUtc(),
        lastOpenedAt: null,
        isFavorite: false,
        trashedAt: null,
        tags: draft.tags,
        pages: createdPages,
      );
      _documents[document.documentId] = document;
      try {
        await _writeIndex();
      } on Object {
        _documents.remove(document.documentId);
        rethrow;
      }
      return document;
    } on Object {
      for (final assetId in createdAssetIds) {
        await _storage.deleteAsset(assetId);
      }
      rethrow;
    }
  }

  Future<LibraryDocument> _change(
    String documentId,
    LibraryDocument Function(LibraryDocument document) change,
  ) {
    return _exclusive(() async {
      await _ensureLoaded();
      final current = _documents[documentId];
      if (current == null) {
        throw StateError('Library document is unavailable.');
      }
      final updated = change(current);
      _documents[documentId] = updated;
      try {
        await _writeIndex();
      } on Object {
        _documents[documentId] = current;
        rethrow;
      }
      return updated;
    });
  }

  Future<void> _ensureLoaded() async {
    if (_loaded) {
      return;
    }
    final support = await getApplicationSupportDirectory();
    _root = Directory(path.join(support.path, 'library'));
    await _root!.create(recursive: true);
    final encrypted = await _storage.readJson(_indexRecordId);
    if (encrypted != null) {
      if (encrypted['documents'] is! List<dynamic>) {
        throw const FormatException('Encrypted library index is invalid.');
      }
      for (final value in encrypted['documents'] as List<dynamic>) {
        final document = await _decodeDocument(value as Map<String, dynamic>);
        _documents[document.documentId] = document;
      }
    } else {
      final file = File(path.join(_root!.path, 'index-v1.json'));
      if (await file.exists()) {
        final decoded = jsonDecode(await file.readAsString());
        if (decoded is! Map<String, dynamic> ||
            decoded['documents'] is! List<dynamic>) {
          throw const FormatException('Library index is invalid.');
        }
        for (final value in decoded['documents'] as List<dynamic>) {
          final legacy = _decodeLegacyDocument(value as Map<String, dynamic>);
          final migrated = await _secureLegacyDocument(legacy);
          _documents[migrated.documentId] = migrated;
        }
        await _writeIndex();
        await _deleteLegacyLibrary();
      }
    }
    _loaded = true;
    final expired = _documents.values
        .where((document) {
          final trashedAt = document.trashedAt;
          return trashedAt != null &&
              DateTime.now().toUtc().difference(trashedAt) >= _trashRetention;
        })
        .toList(growable: false);
    if (expired.isNotEmpty) {
      for (final document in expired) {
        _documents.remove(document.documentId);
        await _deleteDocumentAssets(document);
      }
      await _writeIndex();
    }
  }

  Future<void> _writeIndex() {
    return _storage.writeJson(_indexRecordId, <String, Object?>{
      'schemaVersion': 2,
      'documents': _documents.values.map(_encodeDocument).toList(),
    });
  }

  Map<String, Object?> _encodeDocument(LibraryDocument document) {
    return <String, Object?>{
      'id': document.documentId,
      'title': document.title,
      'createdAt': document.createdAt.toIso8601String(),
      'updatedAt': document.updatedAt.toIso8601String(),
      'lastOpenedAt': document.lastOpenedAt?.toIso8601String(),
      'favorite': document.isFavorite,
      'trashedAt': document.trashedAt?.toIso8601String(),
      'tags': document.tags,
      'pages': document.pages.map((page) {
        return <String, Object?>{
          'id': page.pageId,
          'index': page.pageIndex,
          'originalAssetId': _requireAssetId(page.originalImage.uri),
          'originalWidth': page.originalImage.width,
          'originalHeight': page.originalImage.height,
          'approvedAssetId': _requireAssetId(page.approvedImage.uri),
          'approvedWidth': page.approvedImage.width,
          'approvedHeight': page.approvedImage.height,
          'rotation': page.rotationQuarterTurns,
          'ocrText': page.ocrText,
        };
      }).toList(),
    };
  }

  Future<LibraryDocument> _decodeDocument(Map<String, dynamic> value) async {
    final id = value['id'] as String;
    _validateId(id);
    final pages = <LibraryDocumentPage>[];
    for (final raw in value['pages'] as List<dynamic>) {
      final page = raw as Map<String, dynamic>;
      final original = await _storage.materializeFile(
        page['originalAssetId'] as String,
      );
      final approvedId = page['approvedAssetId'] as String;
      final approved = approvedId == original.assetId
          ? original
          : await _storage.materializeFile(approvedId);
      pages.add(
        LibraryDocumentPage(
          pageId: page['id'] as String,
          pageIndex: page['index'] as int,
          originalImage: SessionImageReference(
            uri: original.uri,
            width: page['originalWidth'] as int,
            height: page['originalHeight'] as int,
          ),
          approvedImage: SessionImageReference(
            uri: approved.uri,
            width: page['approvedWidth'] as int,
            height: page['approvedHeight'] as int,
          ),
          rotationQuarterTurns: page['rotation'] as int,
          ocrText: page['ocrText'] as String,
        ),
      );
    }
    return LibraryDocument(
      documentId: id,
      title: value['title'] as String,
      createdAt: DateTime.parse(value['createdAt'] as String),
      updatedAt: DateTime.parse(value['updatedAt'] as String),
      lastOpenedAt: value['lastOpenedAt'] == null
          ? null
          : DateTime.parse(value['lastOpenedAt'] as String),
      isFavorite: value['favorite'] as bool,
      trashedAt: value['trashedAt'] == null
          ? null
          : DateTime.parse(value['trashedAt'] as String),
      tags: (value['tags'] as List<dynamic>).cast<String>(),
      pages: pages,
    );
  }

  LibraryDocument _decodeLegacyDocument(Map<String, dynamic> value) {
    final id = value['id'] as String;
    _validateId(id);
    final directory = path.join(_root!.path, 'documents', id);
    final pages = (value['pages'] as List<dynamic>)
        .map((raw) {
          final page = raw as Map<String, dynamic>;
          return LibraryDocumentPage(
            pageId: page['id'] as String,
            pageIndex: page['index'] as int,
            originalImage: SessionImageReference(
              uri: Uri.file(path.join(directory, page['original'] as String)),
              width: page['originalWidth'] as int,
              height: page['originalHeight'] as int,
            ),
            approvedImage: SessionImageReference(
              uri: Uri.file(path.join(directory, page['approved'] as String)),
              width: page['approvedWidth'] as int,
              height: page['approvedHeight'] as int,
            ),
            rotationQuarterTurns: page['rotation'] as int,
            ocrText: page['ocrText'] as String,
          );
        })
        .toList(growable: false);
    return LibraryDocument(
      documentId: id,
      title: value['title'] as String,
      createdAt: DateTime.parse(value['createdAt'] as String),
      updatedAt: DateTime.parse(value['updatedAt'] as String),
      lastOpenedAt: value['lastOpenedAt'] == null
          ? null
          : DateTime.parse(value['lastOpenedAt'] as String),
      isFavorite: value['favorite'] as bool,
      tags: (value['tags'] as List<dynamic>).cast<String>(),
      pages: pages,
    );
  }

  Future<LibraryDocument> _secureLegacyDocument(
    LibraryDocument document,
  ) async {
    final pages = <LibraryDocumentPage>[];
    for (final page in document.pages) {
      final prefix = 'library/${document.documentId}/${page.pageId}';
      final original = await _storage.protectFile(
        source: page.originalImage.uri,
        assetId: '$prefix/original',
        deleteSource: false,
      );
      final approved = page.originalImage.uri == page.approvedImage.uri
          ? original
          : await _storage.protectFile(
              source: page.approvedImage.uri,
              assetId: '$prefix/approved',
              deleteSource: false,
            );
      pages.add(
        LibraryDocumentPage(
          pageId: page.pageId,
          pageIndex: page.pageIndex,
          originalImage: SessionImageReference(
            uri: original.uri,
            width: page.originalImage.width,
            height: page.originalImage.height,
          ),
          approvedImage: SessionImageReference(
            uri: approved.uri,
            width: page.approvedImage.width,
            height: page.approvedImage.height,
          ),
          rotationQuarterTurns: page.rotationQuarterTurns,
          ocrText: page.ocrText,
        ),
      );
    }
    return LibraryDocument(
      documentId: document.documentId,
      title: document.title,
      createdAt: document.createdAt,
      updatedAt: document.updatedAt,
      lastOpenedAt: document.lastOpenedAt,
      isFavorite: document.isFavorite,
      tags: document.tags,
      pages: pages,
    );
  }

  Future<void> _deleteLegacyLibrary() async {
    final root = _root;
    if (root == null || !await root.exists()) {
      return;
    }
    final support = await getApplicationSupportDirectory();
    final resolvedSupport = path.canonicalize(support.path);
    final resolvedRoot = path.canonicalize(root.path);
    if (!path.isWithin(resolvedSupport, resolvedRoot) ||
        path.basename(resolvedRoot) != 'library') {
      throw StateError('Refusing to remove an unsafe legacy library path.');
    }
    await root.delete(recursive: true);
  }

  Future<void> _deleteDocumentAssets(LibraryDocument document) async {
    final assetIds = <String>{
      for (final page in document.pages)
        _requireAssetId(page.originalImage.uri),
      for (final page in document.pages)
        _requireAssetId(page.approvedImage.uri),
    };
    for (final assetId in assetIds) {
      await _storage.deleteAsset(assetId);
    }
  }

  String _requireAssetId(Uri uri) {
    final assetId = _storage.assetIdFor(uri);
    if (assetId == null) {
      throw StateError('Library content is not protected.');
    }
    return assetId;
  }

  void _validateId(String value) {
    if (!RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(value)) {
      throw ArgumentError.value(value, 'documentId', 'Unsafe identity.');
    }
  }

  void _validateRestoredCollection(List<LibraryDocument> documents) {
    final documentIds = <String>{};
    for (final document in documents) {
      _validateId(document.documentId);
      if (!documentIds.add(document.documentId) || document.pages.isEmpty) {
        throw const FormatException('The restored collection is invalid.');
      }
      final pageIds = <String>{};
      for (final page in document.pages) {
        _validateId(page.pageId);
        if (!pageIds.add(page.pageId) ||
            !page.originalImage.uri.isScheme('file') ||
            !page.approvedImage.uri.isScheme('file')) {
          throw const FormatException('A restored page is invalid.');
        }
      }
    }
  }

  Future<String> _fingerprint(List<LibraryDocument> documents) async {
    final ordered = [...documents]
      ..sort((left, right) => left.documentId.compareTo(right.documentId));
    final logical = ordered
        .map((document) {
          return <String, Object?>{
            'id': document.documentId,
            'title': document.title,
            'createdAt': document.createdAt.toUtc().toIso8601String(),
            'updatedAt': document.updatedAt.toUtc().toIso8601String(),
            'lastOpenedAt': document.lastOpenedAt?.toUtc().toIso8601String(),
            'favorite': document.isFavorite,
            'trashedAt': document.trashedAt?.toUtc().toIso8601String(),
            'tags': document.tags,
            'pages': document.pages
                .map((page) {
                  return <String, Object?>{
                    'id': page.pageId,
                    'index': page.pageIndex,
                    'originalWidth': page.originalImage.width,
                    'originalHeight': page.originalImage.height,
                    'approvedWidth': page.approvedImage.width,
                    'approvedHeight': page.approvedImage.height,
                    'rotation': page.rotationQuarterTurns,
                    'ocrText': page.ocrText,
                  };
                })
                .toList(growable: false),
          };
        })
        .toList(growable: false);
    final digest = await Sha256().hash(utf8.encode(jsonEncode(logical)));
    return base64UrlEncode(digest.bytes);
  }

  Future<T> _exclusive<T>(Future<T> Function() action) {
    final completer = Completer<T>();
    _tail = _tail.catchError((_) {}).then((_) async {
      try {
        completer.complete(await action());
      } on Object catch (error, stackTrace) {
        completer.completeError(error, stackTrace);
      }
    });
    return completer.future;
  }
}
