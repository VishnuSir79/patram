import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patram/features/scanner/data/datasources/camera_data_source.dart';
import 'package:patram/features/scanner/data/datasources/opencv_document_engine.dart';
import 'package:patram/features/scanner/domain/entities/document_geometry.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('in.patram.app/document_vision');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() async {
    messenger.setMockMethodCallHandler(channel, null);
  });

  test('maps live detection and sends only luminance geometry', () async {
    MethodCall? receivedCall;
    messenger.setMockMethodCallHandler(channel, (call) async {
      receivedCall = call;
      return <String, Object?>{
        'detected': true,
        'confidence': 0.86,
        'corners': <double>[0.1, 0.08, 0.9, 0.07, 0.92, 0.94, 0.08, 0.93],
      };
    });
    final frame = CameraFrameData(
      luminance: Uint8List.fromList([1, 2, 3, 4]),
      width: 2,
      height: 2,
      rowStride: 2,
      rotationDegrees: 90,
      mirrored: false,
      observedAt: DateTime.utc(2026),
    );

    const regionHint = DocumentCorners(
      topLeft: NormalizedPoint(x: 0.2, y: 0.2),
      topRight: NormalizedPoint(x: 0.8, y: 0.2),
      bottomRight: NormalizedPoint(x: 0.8, y: 0.8),
      bottomLeft: NormalizedPoint(x: 0.2, y: 0.8),
    );
    final result = await const OpenCvDocumentEngine().detectFrame(
      frame,
      regionHint: regionHint,
    );

    expect(receivedCall?.method, 'detectFrame');
    expect(result?.confidence, 0.86);
    expect(result?.corners.topLeft, const NormalizedPoint(x: 0.1, y: 0.08));
    final arguments = receivedCall?.arguments as Map<Object?, Object?>;
    expect(arguments.keys, isNot(contains('path')));
    expect(arguments['luminance'], isA<Uint8List>());
    expect(arguments['regionHint'], <double>[
      0.2,
      0.2,
      0.8,
      0.2,
      0.8,
      0.8,
      0.2,
      0.8,
    ]);
  });

  test('maps captured analysis and perspective-correction results', () async {
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return switch (call.method) {
        'detectImage' => <String, Object?>{
          'detected': false,
          'confidence': 0.0,
          'width': 2400,
          'height': 3200,
          'preview': Uint8List.fromList([1, 2, 3]),
        },
        'correctPerspective' => <String, Object?>{
          'path': r'C:\Patram\flattened.jpg',
          'width': 2100,
          'height': 2970,
        },
        _ => throw MissingPluginException(),
      };
    });
    final engine = const OpenCvDocumentEngine();
    final original = Uri.file(r'C:\Patram\original.jpg', windows: true);

    final analysis = await engine.detectImage(original);
    final crop = await engine.correct(
      originalUri: original,
      corners: const DocumentCorners.fallback(),
      quarterTurns: 1,
    );

    expect(analysis.result, isNull);
    expect(analysis.imageSize.width, 2400);
    expect(analysis.previewBytes, [1, 2, 3]);
    expect(crop.imageSize, isA<DocumentImageSize>());
    expect(crop.imageSize.width, 2100);
    expect(calls.map((call) => call.method), [
      'detectImage',
      'correctPerspective',
    ]);
    final cropArguments = calls.last.arguments as Map<Object?, Object?>;
    expect(cropArguments['quarterTurns'], 1);
    expect(cropArguments['corners'], hasLength(8));
  });
}
