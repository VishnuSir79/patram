import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patram/features/document_session/domain/entities/session_image.dart';
import 'package:patram/features/image_enhancement/data/datasources/opencv_image_enhancement_engine.dart';
import 'package:patram/features/image_enhancement/domain/entities/image_enhancement_failure.dart';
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
          'pipeline':
              (call.arguments as Map<Object?, Object?>)['filter']! as String,
          'hardwareAccelerated': false,
        },
        'applyEnhancement' => <String, Object>{
          'path': '/data/user/0/in.patram.app/files/enhanced.jpg',
          'width': 1200,
          'height': 1600,
          'pipeline':
              (call.arguments as Map<Object?, Object?>)['filter']! as String,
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
      SessionEnhancementFilter.ultra,
    );

    final preview = await engine.renderPreview(
      source: source,
      filter: SessionEnhancementFilter.ultra,
      parameters: parameters,
      maximumDimension: 1600,
    );
    final output = await engine.renderOutput(
      source: source,
      filter: SessionEnhancementFilter.ultra,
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
    expect(previewArguments['filter'], 'ultra');
    expect(previewArguments['adaptiveContrast'], parameters.adaptiveContrast);
    expect(previewArguments['deskewDegrees'], isZero);
    expect(previewArguments['maximumDimension'], 1600);
    final outputArguments = calls[1].arguments as Map<Object?, Object?>;
    final previewRecipe = Map<Object?, Object?>.of(previewArguments)
      ..remove('maximumDimension');
    expect(outputArguments, previewRecipe);
  });

  test('keeps Magic Color and Ultra on distinct native routes', () async {
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      final arguments = call.arguments as Map<Object?, Object?>;
      return <String, Object>{
        'bytes': Uint8List.fromList([1]),
        'pipeline': arguments['filter']! as String,
        'hardwareAccelerated': false,
      };
    });
    const engine = OpenCvImageEnhancementEngine();
    final source = SessionImageReference(
      uri: Uri.parse('file:///source.jpg'),
      width: 1200,
      height: 1600,
    );
    const parametersBuilder = BuildEnhancementParameters();

    for (final filter in <SessionEnhancementFilter>[
      SessionEnhancementFilter.magicColor,
      SessionEnhancementFilter.ultra,
    ]) {
      await engine.renderPreview(
        source: source,
        filter: filter,
        parameters: parametersBuilder(filter),
        maximumDimension: 1280,
      );
    }

    final magicArguments = calls[0].arguments as Map<Object?, Object?>;
    final ultraArguments = calls[1].arguments as Map<Object?, Object?>;
    expect(magicArguments['filter'], 'magicColor');
    expect(ultraArguments['filter'], 'ultra');
    expect(
      magicArguments['adaptiveContrast'],
      isNot(ultraArguments['adaptiveContrast']),
    );
    expect(
      magicArguments['colorSaturation'],
      isNot(ultraArguments['colorSaturation']),
    );
  });

  test('rejects a native result produced by the wrong pipeline', () async {
    messenger.setMockMethodCallHandler(channel, (_) async {
      return <String, Object>{
        'bytes': Uint8List.fromList([1]),
        'pipeline': 'magicColor',
        'hardwareAccelerated': false,
      };
    });
    const engine = OpenCvImageEnhancementEngine();
    final source = SessionImageReference(
      uri: Uri.parse('file:///source.jpg'),
      width: 1200,
      height: 1600,
    );

    expect(
      engine.renderPreview(
        source: source,
        filter: SessionEnhancementFilter.ultra,
        parameters: const BuildEnhancementParameters()(
          SessionEnhancementFilter.ultra,
        ),
        maximumDimension: 1280,
      ),
      throwsA(isA<ImageEnhancementFailure>()),
    );
  });
}
