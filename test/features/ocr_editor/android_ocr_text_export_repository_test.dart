import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patram/features/ocr_editor/data/repositories/android_ocr_text_export_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('hands approved OCR text to the Android share boundary', () async {
    const channel = MethodChannel('test/ocr-text-export');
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
    final repository = AndroidOcrTextExportRepository(channel);

    await repository.shareText(
      title: 'Invoice',
      text: 'Approved recognized text',
    );

    expect(invocation?.method, 'shareText');
    expect(invocation?.arguments, {
      'title': 'Invoice',
      'text': 'Approved recognized text',
    });
  });
}
