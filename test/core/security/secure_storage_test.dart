import 'package:flutter_test/flutter_test.dart';
import 'package:patram/core/security/secure_storage.dart';

void main() {
  test(
    'secure storage isolates records and erases every asset and record',
    () async {
      final storage = VolatileSecureStorage();
      final source = Uri.parse('file:///private/page.jpg');

      final protected = await storage.protectFile(
        source: source,
        assetId: 'documents/document-1/page-1',
      );
      await storage.writeJson('documents/document-1/metadata', {
        'title': 'Identity document',
        'text': 'Sensitive OCR text',
        'nested': <String, Object?>{'favorite': true},
      });

      final firstRead = await storage.readJson('documents/document-1/metadata');
      (firstRead!['nested'] as Map<String, Object?>)['favorite'] = false;
      final secondRead = await storage.readJson(
        'documents/document-1/metadata',
      );

      expect(storage.assetIdFor(protected.uri), 'documents/document-1/page-1');
      expect(
        (secondRead!['nested'] as Map<String, Object?>)['favorite'],
        isTrue,
      );

      await storage.eraseAll();

      expect(
        storage.materializeFile('documents/document-1/page-1'),
        throwsStateError,
      );
      expect(await storage.readJson('documents/document-1/metadata'), isNull);
    },
  );

  test('platform secure storage rejects unsafe record identities locally', () {
    final storage = PlatformSecureStorage();

    expect(
      () => storage.writeJson('../outside', const {}),
      throwsArgumentError,
    );
  });
}
