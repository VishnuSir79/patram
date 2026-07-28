import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:patram/core/security/secure_storage.dart';
import 'package:patram/features/document_session/presentation/providers/document_session_provider.dart';
import 'package:patram/features/library/data/repositories/android_image_export_repository.dart';
import 'package:patram/features/library/data/repositories/file_library_repository.dart';
import 'package:patram/features/library/domain/entities/library_document.dart';
import 'package:patram/features/library/domain/repositories/image_export_repository.dart';
import 'package:patram/features/library/domain/repositories/library_repository.dart';
import 'package:patram/features/library/domain/repositories/library_trash_repository.dart';
import 'package:patram/features/library/domain/usecases/search_library.dart';
import 'package:patram/features/library/presentation/providers/library_state.dart';
import 'package:patram/features/ocr_editor/domain/entities/ocr_editable_document.dart';

final fileLibraryRepositoryProvider = Provider<FileLibraryRepository>((ref) {
  return FileLibraryRepository(ref.watch(secureStorageProvider));
});

final libraryRepositoryProvider = Provider<LibraryRepository>((ref) {
  return ref.watch(fileLibraryRepositoryProvider);
});

final libraryTrashRepositoryProvider = Provider<LibraryTrashRepository>((ref) {
  return ref.watch(fileLibraryRepositoryProvider);
});

final imageExportRepositoryProvider = Provider<ImageExportRepository>((ref) {
  return const AndroidImageExportRepository();
});

final libraryClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

final libraryIdFactoryProvider = Provider<String Function()>((ref) {
  final random = Random.secure();
  return () => List<int>.generate(
    16,
    (_) => random.nextInt(256),
  ).map((value) => value.toRadixString(16).padLeft(2, '0')).join();
});

final libraryControllerProvider =
    NotifierProvider<LibraryController, LibraryState>(LibraryController.new);

final class LibraryController extends Notifier<LibraryState> {
  late final LibraryRepository _repository;
  late final DateTime Function() _clock;
  late final String Function() _createId;
  final _search = const SearchLibrary();

  @override
  LibraryState build() {
    _repository = ref.watch(libraryRepositoryProvider);
    _clock = ref.watch(libraryClockProvider);
    _createId = ref.watch(libraryIdFactoryProvider);
    Future<void>.microtask(refresh);
    return const LibraryState.initial();
  }

  Future<void> refresh() async {
    state = state.copyWith(
      status: LibraryStatus.loading,
      clearFailure: true,
      revision: state.revision + 1,
    );
    try {
      final documents = await _repository.readAll();
      _setDocuments(documents, status: LibraryStatus.ready);
    } on Object {
      state = state.copyWith(
        status: LibraryStatus.failure,
        failureMessage: 'Your local library could not be opened.',
        revision: state.revision + 1,
      );
    }
  }

  Future<LibraryDocument> saveFromOcr(OcrEditableDocument document) async {
    final session = ref.read(scanSessionRepositoryProvider).readActive();
    if (session == null || session.sessionId != document.sessionId) {
      throw StateError('The approved scan session is unavailable.');
    }
    final draft = LibraryDocumentDraft(
      documentId: _createId(),
      title: document.title.trim(),
      createdAt: _clock(),
      tags: const [],
      pages: document.pages
          .map((editablePage) {
            final page = session.pages.firstWhere(
              (candidate) => candidate.pageId == editablePage.pageId,
            );
            return LibraryPageInput(
              pageId: page.pageId,
              originalImage: page.originalImage,
              approvedImage: page.currentPreviewImage,
              rotationQuarterTurns: page.rotationMetadata.quarterTurns,
              ocrText: editablePage.text,
            );
          })
          .toList(growable: false),
    );
    return _mutate(() => _repository.create(draft));
  }

  Future<LibraryDocument> rename(String documentId, String title) {
    return _mutate(() => _repository.rename(documentId, title, _clock()));
  }

  Future<LibraryDocument> duplicate(String documentId) {
    return _mutate(
      () => _repository.duplicate(documentId, _createId(), _clock()),
    );
  }

  Future<LibraryDocument> toggleFavorite(LibraryDocument document) {
    return _mutate(
      () => _repository.setFavorite(
        document.documentId,
        !document.isFavorite,
        _clock(),
      ),
    );
  }

  Future<LibraryDocument> markOpened(String documentId) {
    return _mutate(() => _repository.markOpened(documentId, _clock()));
  }

  Future<void> delete(String documentId) async {
    state = state.copyWith(isMutating: true, clearFailure: true);
    try {
      await _repository.delete(documentId);
      _setDocuments(await _repository.readAll());
    } on Object {
      state = state.copyWith(
        isMutating: false,
        failureMessage: 'The document could not be deleted.',
        revision: state.revision + 1,
      );
      rethrow;
    }
  }

  void setQuery(String value) {
    state = state.copyWith(query: value);
    _recompute();
  }

  void setFilter(LibraryFilter value) {
    state = state.copyWith(filter: value);
    _recompute();
  }

  void setSort(LibrarySort value) {
    state = state.copyWith(sort: value);
    _recompute();
  }

  void setView(LibraryView value) {
    state = state.copyWith(view: value, revision: state.revision + 1);
  }

  Future<LibraryDocument> _mutate(
    Future<LibraryDocument> Function() operation,
  ) async {
    state = state.copyWith(isMutating: true, clearFailure: true);
    try {
      final result = await operation();
      _setDocuments(await _repository.readAll());
      return result;
    } on Object {
      state = state.copyWith(
        isMutating: false,
        failureMessage: 'The change could not be saved.',
        revision: state.revision + 1,
      );
      rethrow;
    }
  }

  void _setDocuments(
    List<LibraryDocument> documents, {
    LibraryStatus status = LibraryStatus.ready,
  }) {
    state = state.copyWith(
      status: status,
      documents: List.unmodifiable(documents),
      isMutating: false,
      clearFailure: true,
    );
    _recompute();
  }

  void _recompute() {
    state = state.copyWith(
      visibleDocuments: _search(
        documents: state.documents,
        query: state.query,
        filter: state.filter,
        sort: state.sort,
        now: _clock(),
      ),
      revision: state.revision + 1,
    );
  }
}
