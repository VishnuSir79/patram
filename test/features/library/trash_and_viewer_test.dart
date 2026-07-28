import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patram/features/document_session/domain/entities/session_image.dart';
import 'package:patram/features/document_session/domain/repositories/session_image_repository.dart';
import 'package:patram/features/document_session/presentation/providers/document_session_provider.dart';
import 'package:patram/features/library/domain/entities/library_document.dart';
import 'package:patram/features/library/domain/repositories/library_trash_repository.dart';
import 'package:patram/features/library/presentation/pages/document_viewer_page.dart';
import 'package:patram/features/library/presentation/pages/trash_page.dart';
import 'package:patram/features/library/presentation/providers/library_provider.dart';

void main() {
  testWidgets('Trash restores a document and exposes permanent deletion', (
    tester,
  ) async {
    final repository = _TrashRepository([_document(trashed: true)]);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          libraryTrashRepositoryProvider.overrideWithValue(repository),
        ],
        child: const MaterialApp(home: TrashPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('House papers'), findsOneWidget);
    await tester.tap(find.byTooltip('Actions'));
    await tester.pumpAndSettle();
    expect(find.text('Delete permanently'), findsOneWidget);

    await tester.tap(find.text('Restore'));
    await tester.pumpAndSettle();

    expect(repository.restoredIds, ['document-1']);
    expect(find.text('Trash is empty'), findsOneWidget);
  });

  testWidgets('Trash permanently deletes only after confirmation', (
    tester,
  ) async {
    final repository = _TrashRepository([_document(trashed: true)]);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          libraryTrashRepositoryProvider.overrideWithValue(repository),
        ],
        child: const MaterialApp(home: TrashPage()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete permanently'));
    await tester.pumpAndSettle();

    expect(find.text('Delete permanently?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(repository.permanentlyDeletedIds, ['document-1']);
    expect(find.text('Trash is empty'), findsOneWidget);
  });

  testWidgets('viewer navigates pages and shows each page OCR text', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionImageRepositoryProvider.overrideWithValue(
            const _ImageRepository(),
          ),
        ],
        child: MaterialApp(home: DocumentViewerPage(document: _document())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Page 1 of 2'), findsOneWidget);
    await tester.tap(find.text('Document text'));
    await tester.pumpAndSettle();
    expect(find.text('First page text'), findsOneWidget);

    await tester.drag(find.byType(PageView), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(find.text('Page 2 of 2'), findsOneWidget);
    expect(find.text('Second page text'), findsOneWidget);
  });
}

LibraryDocument _document({bool trashed = false}) {
  final timestamp = DateTime.utc(2026, 7, 25);
  return LibraryDocument(
    documentId: 'document-1',
    title: 'House papers',
    createdAt: timestamp,
    updatedAt: timestamp,
    lastOpenedAt: null,
    isFavorite: false,
    trashedAt: trashed ? timestamp : null,
    tags: const [],
    pages: [_page(0, 'First page text'), _page(1, 'Second page text')],
  );
}

LibraryDocumentPage _page(int index, String text) {
  final image = SessionImageReference(
    uri: Uri.parse('file:///page-$index.jpg'),
    width: 1200,
    height: 1600,
  );
  return LibraryDocumentPage(
    pageId: 'page-$index',
    pageIndex: index,
    originalImage: image,
    approvedImage: image,
    rotationQuarterTurns: 0,
    ocrText: text,
  );
}

final class _TrashRepository implements LibraryTrashRepository {
  _TrashRepository(List<LibraryDocument> documents)
    : _documents = List.of(documents);

  final List<LibraryDocument> _documents;
  final List<String> restoredIds = [];
  final List<String> permanentlyDeletedIds = [];

  @override
  Future<void> deletePermanently(String documentId) async {
    permanentlyDeletedIds.add(documentId);
    _documents.removeWhere((document) => document.documentId == documentId);
  }

  @override
  Future<void> eraseLibrary() async {
    _documents.clear();
  }

  @override
  Future<List<LibraryDocument>> readTrash() async => List.of(_documents);

  @override
  Future<LibraryDocument> restore(
    String documentId,
    DateTime restoredAt,
  ) async {
    restoredIds.add(documentId);
    final document = _documents.firstWhere(
      (value) => value.documentId == documentId,
    );
    _documents.remove(document);
    return document.copyWith(updatedAt: restoredAt, clearTrashedAt: true);
  }
}

final class _ImageRepository implements SessionImageRepository {
  const _ImageRepository();

  static final Uint8List _pixel = Uint8List.fromList(
    base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
    ),
  );

  @override
  void clearCache() {}

  @override
  Future<Uint8List> load(
    SessionImageReference image,
    SessionImageVariant variant,
  ) async {
    return _pixel;
  }
}
