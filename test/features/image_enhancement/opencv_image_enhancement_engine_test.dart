import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patram/features/document_session/domain/entities/session_image.dart';
import 'package:patram/features/image_enhancement/data/datasources/opencv_image_enhancement_engine.dart';
import 'package:patram/features/image_enhancement/domain/usecases/build_enhancement_parameters.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('in.patram.app/document_vision');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
  });

  test('sends versioned recipe inputs and validates native outputs', () async {
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return switch (call.method) {
        'enhancePreview' => <String, Object>{
          'bytes': Uint8List.fromList([1, 2, 3]),
          'hardwareAccelerated': false,
        },
        'applyEnhancement' => <String, Object>{
          'path': '/data/user/0/in.patram.app/files/enhanced.jpg',
          'width': 1200,
          'height': 1600,
          'hardwareAccelerated': false,
        },
        'commitEnhancement' || 'discardEnhancement' => true,
        _ => null,
      };
    });
    const engine = OpenCvImageEnhancementEngine();
    final source = SessionImageReference(
      uri: Uri.parse('file:///source.jpg'),
      width: 1200,
      height: 1600,
    );
    final parameters = const BuildEnhancementParameters()(
      SessionEnhancementFilter.magicColor,
    );

    final preview = await engine.renderPreview(
      source: source,
      filter: SessionEnhancementFilter.magicColor,
      parameters: parameters,
      maximumDimension: 1600,
    );
    final output = await engine.renderOutput(
      source: source,
      filter: SessionEnhancementFilter.magicColor,
      parameters: parameters,
    );
    await engine.commitOutput(output.image);

    expect(preview.bytes, [1, 2, 3]);
    expect(output.image.width, 1200);
    expect(calls.map((call) => call.method), [
      'enhancePreview',
      'applyEnhancement',
      'commitEnhancement',
    ]);
    final previewArguments = calls.first.arguments as Map<Object?, Object?>;
    expect(previewArguments['filter'], 'magicColor');
    expect(previewArguments['adaptiveContrast'], parameters.adaptiveContrast);
    expect(previewArguments['deskewDegrees'], isZero);
    expect(previewArguments['maximumDimension'], 1600);
  });
}
