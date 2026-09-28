import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patram/features/document_session/domain/entities/session_image.dart';
import 'package:patram/features/document_session/domain/repositories/session_image_repository.dart';
import 'package:patram/features/document_session/presentation/providers/document_session_provider.dart';
import 'package:patram/features/ocr/domain/entities/ocr_document.dart';
import 'package:patram/features/ocr_editor/domain/entities/ocr_editable_document.dart';
import 'package:patram/features/ocr_editor/domain/repositories/ocr_editor_repository.dart';
import 'package:patram/features/ocr_editor/presentation/pages/ocr_editor_page.dart';
import 'package:patram/features/ocr_editor/presentation/providers/ocr_editor_provider.dart';

void main() {
  testWidgets('shows image/text review and saves edited text', (tester) async {
    final repository = _Repository(_document());
    OcrEditableDocument? savedToLibrary;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ocrEditorRepositoryProvider.overrideWithValue(repository),
          sessionImageRepositoryProvider.overrideWithValue(
            const _ImageRepository(),
          ),
        ],
        child: MaterialApp(
          home: OcrEditorPage(
            sessionId: 'session-1',
            onSaveToLibrary: (document) async => savedToLibrary = document,
            onCreatePdf: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Review Text'), findsOneWidget);
    expect(find.text('Page 1 of 1'), findsOneWidget);
    expect(find.text('Save to Library'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.more_vert_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Copy this page'), findsOneWidget);
    expect(find.text('Copy all text'), findsOneWidget);
    expect(find.text('Share all text'), findsOneWidget);
    await tester.tapAt(Offset.zero);
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextField, 'Editable text'),
      'Corrected invoice text',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    await tester.tap(find.text('Save to Library'));
    await tester.pumpAndSettle();

    expect(savedToLibrary?.pages.single.text, 'Corrected invoice text');
    expect(repository.saved?.pages.single.text, 'Corrected invoice text');
  });

  testWidgets('does not hand off text when durable save fails', (tester) async {
    final repository = _Repository(_document(), failSave: true);
    var handoffCalls = 0;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ocrEditorRepositoryProvider.overrideWithValue(repository),
          sessionImageRepositoryProvider.overrideWithValue(
            const _ImageRepository(),
          ),
        ],
        child: MaterialApp(
          home: OcrEditorPage(
            sessionId: 'session-1',
            onSaveToLibrary: (document) async => handoffCalls += 1,
            onCreatePdf: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Save to Library'));
    await tester.pumpAndSettle();

    expect(handoffCalls, isZero);
    expect(find.text('Changes could not be saved. Try again.'), findsOneWidget);
  });
}

OcrEditableDocument _document() {
  return OcrEditableDocument(
    sessionId: 'session-1',
    createdAt: DateTime.utc(2026, 7, 20),
    title: 'Invoice',
    pages: [
      OcrEditablePage(
        pageId: 'page-1',
        pageIndex: 0,
        image: SessionImageReference(
          uri: Uri.file('page.jpg'),
          width: 1,
          height: 1,
        ),
        rotationQuarterTurns: 0,
        sourceText: 'Invoice text',
        text: 'Invoice text',
        lines: const [
          OcrTextLine(
            text: 'Invoice text',
            boundingBox: OcrBoundingBox(
              left: 0.1,
              top: 0.1,
              right: 0.9,
              bottom: 0.3,
            ),
            confidence: 0.9,
          ),
        ],
      ),
    ],
  );
}

final class _Repository implements OcrEditorRepository {
  _Repository(this.document, {this.failSave = false});

  final OcrEditableDocument document;
  final bool failSave;
  OcrEditableDocument? saved;

  @override
  Future<OcrEditableDocument> load(String sessionId) async => document;

  @override
  Future<void> save(OcrEditableDocument document) async {
    if (failSave) {
      throw StateError('Test persistence failure.');
    }
    saved = document;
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
