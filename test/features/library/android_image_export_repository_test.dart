import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patram/features/document_session/domain/entities/session_image.dart';
import 'package:patram/features/library/data/repositories/android_image_export_repository.dart';
import 'package:patram/features/library/domain/entities/library_document.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'batches selected document pages into one Android share handoff',
    () async {
      const channel = MethodChannel('test/image-export');
      MethodCall? invocation;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            invocation = call;
            return null;
          });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null);
      });
      final repository = AndroidImageExportRepository(channel);

      await repository.shareDocumentsImages([
        _document(id: 'one', title: 'One'),
        _document(id: 'two', title: 'Two'),
      ]);

      expect(invocation?.method, 'shareImages');
      final arguments = invocation?.arguments as Map<Object?, Object?>;
      expect(arguments['title'], '2 Patram documents');
      expect(arguments['pages'], hasLength(2));
    },
  );
}

LibraryDocument _document({required String id, required String title}) {
  final image = SessionImageReference(
    uri: Uri.file('$id.jpg'),
    width: 100,
    height: 140,
  );
  return LibraryDocument(
    documentId: id,
    title: title,
    createdAt: DateTime.utc(2026, 7, 30),
    updatedAt: DateTime.utc(2026, 7, 30),
    lastOpenedAt: null,
    isFavorite: false,
    tags: const [],
    pages: [
      LibraryDocumentPage(
        pageId: '$id-page',
        pageIndex: 0,
        originalImage: image,
        approvedImage: image,
        rotationQuarterTurns: 0,
        ocrText: '',
      ),
    ],
  );
}
