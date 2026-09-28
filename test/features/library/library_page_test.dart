import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patram/features/document_session/domain/entities/session_image.dart';
import 'package:patram/features/document_session/domain/repositories/session_image_repository.dart';
import 'package:patram/features/document_session/presentation/providers/document_session_provider.dart';
import 'package:patram/features/library/domain/entities/library_document.dart';
import 'package:patram/features/library/domain/repositories/library_repository.dart';
import 'package:patram/features/library/presentation/pages/library_page.dart';
import 'package:patram/features/library/presentation/providers/library_provider.dart';

void main() {
  testWidgets('long press enters accessible multi-select mode', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          libraryRepositoryProvider.overrideWithValue(
            _LibraryRepository([_document()]),
          ),
          sessionImageRepositoryProvider.overrideWithValue(
            const _ImageRepository(),
          ),
        ],
        child: MaterialApp(
          home: LibraryPage(
            onScanDocument: () {},
            onSmartId: () {},
            onOpenDocument: (_) {},
            onTrash: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.longPress(find.text('Utility Bill'));
    await tester.pump();

    expect(find.text('1 selected'), findsOneWidget);
    expect(find.text('Share'), findsOneWidget);
    expect(find.text('Favorite'), findsOneWidget);
    expect(find.text('Delete'), findsOneWidget);
  });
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
    createdAt: DateTime.utc(2026, 7, 30),
    updatedAt: DateTime.utc(2026, 7, 30),
    lastOpenedAt: null,
    isFavorite: false,
    tags: const [],
    pages: [
      LibraryDocumentPage(
        pageId: 'page-1',
        pageIndex: 0,
        originalImage: image,
        approvedImage: image,
        rotationQuarterTurns: 0,
        ocrText: 'Electricity bill',
      ),
    ],
  );
}

final class _LibraryRepository implements LibraryRepository {
  _LibraryRepository(this.documents);

  final List<LibraryDocument> documents;

  @override
  Future<LibraryDocument> create(LibraryDocumentDraft draft) {
    throw UnimplementedError();
  }

  @override
  Future<LibraryDocument> save(LibraryDocumentDraft draft) {
    throw UnimplementedError();
  }

  @override
  Future<void> delete(String documentId) async {}

  @override
  Future<LibraryDocument> duplicate(
    String documentId,
    String duplicateId,
    DateTime createdAt,
  ) {
    throw UnimplementedError();
  }

  @override
  Future<LibraryDocument> markOpened(String documentId, DateTime openedAt) {
    throw UnimplementedError();
  }

  @override
  Future<List<LibraryDocument>> readAll() async => documents;

  @override
  Future<LibraryDocument> rename(
    String documentId,
    String title,
    DateTime changedAt,
  ) {
    throw UnimplementedError();
  }

  @override
  Future<LibraryDocument> setFavorite(
    String documentId,
    bool isFavorite,
    DateTime changedAt,
  ) {
    throw UnimplementedError();
  }
}

final class _ImageRepository implements SessionImageRepository {
  const _ImageRepository();

  static final Uint8List _image = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
  );

  @override
  void clearCache() {}

  @override
  Future<Uint8List> load(
    SessionImageReference image,
    SessionImageVariant variant,
  ) async => _image;
}
