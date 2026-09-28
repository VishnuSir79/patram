import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patram/features/document_session/domain/entities/scan_session.dart';
import 'package:patram/features/document_session/domain/entities/session_image.dart';
import 'package:patram/features/document_session/domain/entities/session_page.dart';
import 'package:patram/features/library/domain/entities/library_document.dart';
import 'package:patram/features/library/domain/repositories/library_repository.dart';
import 'package:patram/features/library/presentation/providers/library_provider.dart';
import 'package:patram/features/library/presentation/providers/library_state.dart';

void main() {
  test('searches OCR and future tags, then manages local documents', () async {
    final repository = _MemoryLibraryRepository([_document()]);
    final container = ProviderContainer(
      overrides: [
        libraryRepositoryProvider.overrideWithValue(repository),
        libraryClockProvider.overrideWithValue(
          () => DateTime.utc(2026, 7, 20, 12),
        ),
        libraryIdFactoryProvider.overrideWithValue(() => 'duplicate-1'),
      ],
    );
    addTearDown(container.dispose);
    final controller = container.read(libraryControllerProvider.notifier);
    await controller.refresh();

    controller.setQuery('electricity');
    expect(
      container.read(libraryControllerProvider).visibleDocuments,
      hasLength(1),
    );
    controller.setQuery('tax');
    expect(
      container.read(libraryControllerProvider).visibleDocuments,
      hasLength(1),
    );

    controller.setQuery('');
    await controller.rename('document-1', 'July Bill');
    expect(repository.documents.single.title, 'July Bill');
    await controller.toggleFavorite(repository.documents.single);
    controller.setFilter(LibraryFilter.favorites);
    expect(
      container.read(libraryControllerProvider).visibleDocuments,
      hasLength(1),
    );

    await controller.duplicate('document-1');
    expect(repository.documents, hasLength(2));
    await controller.delete('duplicate-1');
    expect(repository.documents, hasLength(1));
  });

  test(
    'watched dependency rebuilds preserve the controller without reinitializing',
    () async {
      final repository = _MemoryLibraryRepository([_document()]);
      final container = ProviderContainer(
        overrides: [libraryRepositoryProvider.overrideWithValue(repository)],
      );
      addTearDown(container.dispose);
      final controller = container.read(libraryControllerProvider.notifier);
      await controller.refresh();

      container.invalidate(libraryIdFactoryProvider);
      await container.pump();

      expect(
        container.read(libraryControllerProvider.notifier),
        same(controller),
      );
      expect(
        container.read(libraryControllerProvider).visibleDocuments,
        hasLength(1),
      );

      await controller.refresh();

      expect(
        container.read(libraryControllerProvider).status,
        LibraryStatus.ready,
      );
      expect(
        container.read(libraryControllerProvider).visibleDocuments,
        hasLength(1),
      );
    },
  );

  test(
    'approved scan is stored before OCR and remains searchable later',
    () async {
      final repository = _MemoryLibraryRepository([]);
      final container = ProviderContainer(
        overrides: [libraryRepositoryProvider.overrideWithValue(repository)],
      );
      addTearDown(container.dispose);
      final page = SessionPage.fromInput(
        pageId: 'page-1',
        input: NewSessionPage(
          originalImage: _image('original.jpg'),
          processedImage: _image('approved.jpg'),
        cropMetadata: SessionCropMetadata(
            corners: [
              SessionCropPoint(x: 0, y: 0),
              SessionCropPoint(x: 1, y: 0),
              SessionCropPoint(x: 1, y: 1),
              SessionCropPoint(x: 0, y: 1),
            ],
            sourceQuarterTurns: 0,
          ),
        ),
      );
      final session = ScanSession(
        sessionId: 'session-1',
        createdAt: DateTime.utc(2026, 7, 31),
        pages: [page],
        currentPageId: page.pageId,
        scanMode: ScanMode.document,
        coverPageId: page.pageId,
      );

      final saved = await container
          .read(libraryControllerProvider.notifier)
          .saveFromSession(session);

      expect(saved.documentId, session.sessionId);
      expect(
        saved.pages.single.approvedImage.uri,
        page.currentPreviewImage.uri,
      );
      expect(saved.pages.single.ocrText, isEmpty);
      expect(
        container.read(libraryControllerProvider).visibleDocuments,
        hasLength(1),
      );
    },
  );
}

SessionImageReference _image(String name) {
  return SessionImageReference(uri: Uri.file(name), width: 100, height: 140);
}

LibraryDocument _document() {
  final image = SessionImageReference(
    uri: Uri.file('document.jpg'),
    width: 100,
    height: 140,
  );
  return LibraryDocument(
    documentId: 'document-1',
    title: 'Utility Bill',
    createdAt: DateTime.utc(2026, 7, 19),
    updatedAt: DateTime.utc(2026, 7, 19),
    lastOpenedAt: null,
    isFavorite: false,
    tags: const ['tax'],
    pages: [
      LibraryDocumentPage(
        pageId: 'page-1',
        pageIndex: 0,
        originalImage: image,
        approvedImage: image,
        rotationQuarterTurns: 0,
        ocrText: 'Electricity amount due',
      ),
    ],
  );
}

final class _MemoryLibraryRepository implements LibraryRepository {
  _MemoryLibraryRepository(List<LibraryDocument> documents)
    : documents = [...documents];

  final List<LibraryDocument> documents;

  @override
  Future<List<LibraryDocument>> readAll() async => List.unmodifiable(documents);

  @override
  Future<LibraryDocument> create(LibraryDocumentDraft draft) {
    throw UnimplementedError();
  }

  @override
  Future<LibraryDocument> save(LibraryDocumentDraft draft) async {
    final existingIndex = documents.indexWhere(
      (document) => document.documentId == draft.documentId,
    );
    final existing = existingIndex < 0 ? null : documents[existingIndex];
    final document = LibraryDocument(
      documentId: draft.documentId,
      title: draft.title,
      createdAt: existing?.createdAt ?? draft.createdAt,
      updatedAt: draft.createdAt,
      lastOpenedAt: existing?.lastOpenedAt,
      isFavorite: existing?.isFavorite ?? false,
      tags: draft.tags,
      pages: [
        for (final entry in draft.pages.indexed)
          LibraryDocumentPage(
            pageId: entry.$2.pageId,
            pageIndex: entry.$1,
            originalImage: entry.$2.originalImage,
            approvedImage: entry.$2.approvedImage,
            rotationQuarterTurns: entry.$2.rotationQuarterTurns,
            ocrText: entry.$2.ocrText,
          ),
      ],
    );
    if (existingIndex < 0) {
      documents.add(document);
    } else {
      documents[existingIndex] = document;
    }
    return document;
  }

  @override
  Future<void> delete(String documentId) async {
    documents.removeWhere((document) => document.documentId == documentId);
  }

  @override
  Future<LibraryDocument> duplicate(
    String documentId,
    String duplicateId,
    DateTime createdAt,
  ) async {
    final source = documents.firstWhere(
      (document) => document.documentId == documentId,
    );
    final duplicate = LibraryDocument(
      documentId: duplicateId,
      title: '${source.title} copy',
      createdAt: createdAt,
      updatedAt: createdAt,
      lastOpenedAt: null,
      isFavorite: false,
      tags: source.tags,
      pages: source.pages,
    );
    documents.add(duplicate);
    return duplicate;
  }

  @override
  Future<LibraryDocument> markOpened(
    String documentId,
    DateTime openedAt,
  ) async {
    return _replace(
      documentId,
      (document) => document.copyWith(lastOpenedAt: openedAt),
    );
  }

  @override
  Future<LibraryDocument> rename(
    String documentId,
    String title,
    DateTime changedAt,
  ) async {
    return _replace(
      documentId,
      (document) => document.copyWith(title: title, updatedAt: changedAt),
    );
  }

  @override
  Future<LibraryDocument> setFavorite(
    String documentId,
    bool isFavorite,
    DateTime changedAt,
  ) async {
    return _replace(
      documentId,
      (document) =>
          document.copyWith(isFavorite: isFavorite, updatedAt: changedAt),
    );
  }

  LibraryDocument _replace(
    String id,
    LibraryDocument Function(LibraryDocument) change,
  ) {
    final index = documents.indexWhere((document) => document.documentId == id);
    documents[index] = change(documents[index]);
    return documents[index];
  }
}
