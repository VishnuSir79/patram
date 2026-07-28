import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patram/features/ocr/data/datasources/ml_kit_ocr_data_source.dart';
import 'package:patram/features/ocr/data/datasources/ocr_data_source.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('parses typed Devanagari output and confidence metadata', () async {
    const channel = MethodChannel('test.patram/ocr');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'recognizePage');
      return <String, Object?>{
        'text': 'पत्रम्',
        'script': 'devanagari',
        'confidence': 0.94,
        'engineVersion': 'mlkit-test',
        'languages': <String>['hi'],
        'lines': <Object?>[
          <String, Object?>{
            'text': 'पत्रम्',
            'bounds': <String, Object?>{
              'left': 0.1,
              'top': 0.2,
              'right': 0.9,
              'bottom': 0.3,
            },
            'confidence': 0.94,
            'languageTag': 'hi',
          },
        ],
      };
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    final output = await MlKitOcrDataSource(channel: channel).recognize(
      requestId: 'request-1',
      path: '/private/page.jpg',
      rotationDegrees: 90,
    );

    expect(output.text, 'पत्रम्');
    expect(output.script, 'devanagari');
    expect(output.languages, ['hi']);
    expect(output.confidence, 0.94);
    expect(output.lines.single.languageTag, 'hi');
    expect(output.lines.single.left, 0.1);
  });

  test('maps malformed platform output to a stable data exception', () async {
    const channel = MethodChannel('test.patram/ocr-invalid');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async => 'invalid');
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    expect(
      MlKitOcrDataSource(channel: channel).recognize(
        requestId: 'request-1',
        path: '/private/page.jpg',
        rotationDegrees: 0,
      ),
      throwsA(
        isA<OcrDataException>().having(
          (error) => error.code,
          'code',
          'ocr_invalid_response',
        ),
      ),
    );
  });
}
