import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patram/features/document_session/data/repositories/platform_session_image_repository.dart';
import 'package:patram/features/document_session/domain/entities/session_image.dart';
import 'package:patram/features/document_session/domain/repositories/session_image_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('in.patram.app/document_vision');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
  });

  test(
    'generates and reuses bounded thumbnail and preview derivatives',
    () async {
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return Uint8List.fromList([1, 2, 3]);
      });
      final repository = PlatformSessionImageRepository();
      final image = SessionImageReference(
        uri: Uri.parse('file:///page.jpg'),
        width: 2400,
        height: 3200,
      );

      await repository.load(image, SessionImageVariant.thumbnail);
      await repository.load(image, SessionImageVariant.thumbnail);
      await repository.load(image, SessionImageVariant.preview);

      expect(calls, hasLength(2));
      expect(calls.first.method, 'renderPreview');
      expect(
        (calls.first.arguments as Map<Object?, Object?>)['maximumDimension'],
        256,
      );
      expect(
        (calls.last.arguments as Map<Object?, Object?>)['maximumDimension'],
        1600,
      );

      repository.clearCache();
      await repository.load(image, SessionImageVariant.thumbnail);
      expect(calls, hasLength(3));
    },
  );
}
