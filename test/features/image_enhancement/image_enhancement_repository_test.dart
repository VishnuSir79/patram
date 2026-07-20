import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:patram/features/document_session/domain/entities/session_image.dart';
import 'package:patram/features/image_enhancement/data/datasources/image_enhancement_engine.dart';
import 'package:patram/features/image_enhancement/data/repositories/image_enhancement_repository_impl.dart';
import 'package:patram/features/image_enhancement/domain/entities/image_enhancement_result.dart';
import 'package:patram/features/image_enhancement/domain/usecases/build_enhancement_parameters.dart';

void main() {
  test('caches seven active-page previews and clears on page change', () async {
    final engine = _FakeEngine();
    final repository = ImageEnhancementRepositoryImpl(engine);
    const build = BuildEnhancementParameters();
    final first = _image('first');
    final second = _image('second');

    await repository.renderPreview(
      source: first,
      filter: SessionEnhancementFilter.auto,
      parameters: build(SessionEnhancementFilter.auto),
      maximumDimension: 1600,
    );
    await repository.renderPreview(
      source: first,
      filter: SessionEnhancementFilter.auto,
      parameters: build(SessionEnhancementFilter.auto),
      maximumDimension: 1600,
    );
    expect(engine.previewCalls, 1);

    await repository.renderPreview(
      source: second,
      filter: SessionEnhancementFilter.auto,
      parameters: build(SessionEnhancementFilter.auto),
      maximumDimension: 1600,
    );
    await repository.renderPreview(
      source: first,
      filter: SessionEnhancementFilter.auto,
      parameters: build(SessionEnhancementFilter.auto),
      maximumDimension: 1600,
    );
    expect(engine.previewCalls, 3);
  });

  test('delegates deletion only for explicit uncommitted outputs', () async {
    final engine = _FakeEngine();
    final repository = ImageEnhancementRepositoryImpl(engine);
    final output = _image('output');

    await repository.discardOutput(output);

    expect(engine.discarded, [output]);
  });
}

SessionImageReference _image(String name) {
  return SessionImageReference(
    uri: Uri.parse('file:///$name.jpg'),
    width: 1200,
    height: 1600,
  );
}

final class _FakeEngine implements ImageEnhancementEngine {
  var previewCalls = 0;
  final List<SessionImageReference> discarded = [];

  @override
  Future<void> commitOutput(SessionImageReference output) async {}

  @override
  Future<void> discardOutput(SessionImageReference output) async {
    discarded.add(output);
  }

  @override
  Future<ImageEnhancementPreview> renderPreview({
    required SessionImageReference source,
    required SessionEnhancementFilter filter,
    required SessionEnhancementParameters parameters,
    required int maximumDimension,
  }) async {
    previewCalls += 1;
    return ImageEnhancementPreview(
      bytes: Uint8List.fromList([previewCalls]),
      usedHardwareAcceleration: false,
    );
  }

  @override
  Future<ImageEnhancementOutput> renderOutput({
    required SessionImageReference source,
    required SessionEnhancementFilter filter,
    required SessionEnhancementParameters parameters,
  }) async {
    return ImageEnhancementOutput(
      image: _image('enhanced'),
      usedHardwareAcceleration: false,
    );
  }
}
