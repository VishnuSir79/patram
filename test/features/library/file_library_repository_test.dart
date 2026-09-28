import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patram/core/security/secure_storage.dart';
import 'package:patram/features/document_session/domain/entities/session_image.dart';
import 'package:patram/features/library/data/repositories/file_library_repository.dart';
import 'package:patram/features/library/domain/entities/library_document.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const pathProvider = MethodChannel('plugins.flutter.io/path_provider');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  test(
    'saved scan survives repository recreation and remains searchable',
    () async {
      final root = await Directory.systemTemp.createTemp(
        'patram-library-test-',
      );
      addTearDown(() async {
        messenger.setMockMethodCallHandler(pathProvider, null);
        if (await root.exists()) {
          await root.delete(recursive: true);
        }
      });
      messenger.setMockMethodCallHandler(pathProvider, (call) async {
        if (call.method == 'getApplicationSupportDirectory') {
          return root.path;
        }
        return null;
      });

      final storage = VolatileSecureStorage();
      final source = SessionImageReference(
        uri: Uri.file('${root.path}${Platform.pathSeparator}page.jpg'),
        width: 1200,
        height: 1600,
      );
      final draft = LibraryDocumentDraft(
        documentId: 'scan-session-1',
        title: 'Old receipt',
        createdAt: DateTime.utc(2026, 7, 31, 10),
        tags: const [],
        pages: [
          LibraryPageInput(
            pageId: 'page-1',
            originalImage: source,
            approvedImage: source,
            rotationQuarterTurns: 0,
            ocrText: 'Receipt total 499',
          ),
        ],
      );

      await FileLibraryRepository(storage).save(draft);
      final reopened = await FileLibraryRepository(storage).readAll();

      expect(reopened, hasLength(1));
      expect(reopened.single.documentId, 'scan-session-1');
      expect(reopened.single.title, 'Old receipt');
      expect(reopened.single.pages.single.ocrText, contains('499'));
    },
  );

  test(
    'saving the same scan session updates instead of duplicating history',
    () async {
      final root = await Directory.systemTemp.createTemp(
        'patram-library-test-',
      );
      addTearDown(() async {
        messenger.setMockMethodCallHandler(pathProvider, null);
        if (await root.exists()) {
          await root.delete(recursive: true);
        }
      });
      messenger.setMockMethodCallHandler(pathProvider, (call) async {
        if (call.method == 'getApplicationSupportDirectory') {
          return root.path;
        }
        return null;
      });

      final storage = VolatileSecureStorage();
      final repository = FileLibraryRepository(storage);
      final source = SessionImageReference(
        uri: Uri.file('${root.path}${Platform.pathSeparator}page.jpg'),
        width: 1200,
        height: 1600,
      );
      LibraryDocumentDraft draft(String title, String text, DateTime savedAt) {
        return LibraryDocumentDraft(
          documentId: 'scan-session-1',
          title: title,
          createdAt: savedAt,
          tags: const [],
          pages: [
            LibraryPageInput(
              pageId: 'page-1',
              originalImage: source,
              approvedImage: source,
              rotationQuarterTurns: 0,
              ocrText: text,
            ),
          ],
        );
      }

      await repository.save(
        draft('Receipt', 'Original text', DateTime.utc(2026, 7, 31, 10)),
      );
      await repository.save(
        draft(
          'Updated receipt',
          'Corrected text',
          DateTime.utc(2026, 7, 31, 11),
        ),
      );
      final documents = await repository.readAll();

      expect(documents, hasLength(1));
      expect(documents.single.title, 'Updated receipt');
      expect(documents.single.pages.single.ocrText, 'Corrected text');
    },
  );
}
