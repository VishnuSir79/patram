import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patram/features/document_session/data/repositories/memory_scan_session_repository.dart';
import 'package:patram/features/document_session/domain/entities/session_image.dart';
import 'package:patram/features/document_session/domain/entities/session_page.dart';
import 'package:patram/features/document_session/presentation/providers/document_session_provider.dart';
import 'package:patram/features/image_enhancement/domain/entities/image_enhancement_failure.dart';
import 'package:patram/features/image_enhancement/domain/entities/image_enhancement_result.dart';
import 'package:patram/features/image_enhancement/domain/repositories/image_enhancement_repository.dart';
import 'package:patram/features/image_enhancement/presentation/providers/image_enhancement_provider.dart';
import 'package:patram/features/premium/presentation/providers/premium_provider.dart';

import '../premium/premium_test_doubles.dart';

void main() {
  test(
    'applies one page non-destructively and session undo restores metadata',
    () async {
      final repository = _FakeEnhancementRepository();
      final container = _container(repository);
      addTearDown(container.dispose);
      final sessionController = container.read(
        documentSessionControllerProvider.notifier,
      );
      await sessionController.startSession([_pageInput(1)]);
      final original = container
          .read(documentSessionControllerProvider)
          .session!
          .currentPage!;
      final controller = container.read(
        imageEnhancementControllerProvider.notifier,
      );

      await controller.selectFilter(SessionEnhancementFilter.magicColor);
      final applied = await controller.applyCurrentPage();

      expect(applied, isTrue);
      final page = container
          .read(documentSessionControllerProvider)
          .session!
          .currentPage!;
      expect(page.originalImage, original.originalImage);
      expect(page.processedImage, original.processedImage);
      expect(
        page.enhancementMetadata.filter,
        SessionEnhancementFilter.magicColor,
      );
      expect(page.enhancementMetadata.outputImage, isNotNull);

      sessionController.undo();
      expect(
        container
            .read(documentSessionControllerProvider)
            .session!
            .currentPage!
            .enhancementMetadata,
        SessionEnhancementMetadata.original,
      );
    },
  );

  test(
    'processes a batch sequentially and commits all pages together',
    () async {
      final repository = _FakeEnhancementRepository();
      final container = _container(repository);
      addTearDown(container.dispose);
      await container
          .read(documentSessionControllerProvider.notifier)
          .startSession([_pageInput(1), _pageInput(2), _pageInput(3)]);
      final controller = container.read(
        imageEnhancementControllerProvider.notifier,
      );
      await controller.selectFilter(SessionEnhancementFilter.grayscale);

      final applied = await controller.applyToAllPages();

      expect(applied, isTrue);
      expect(repository.maximumConcurrentOutputs, 1);
      final pages = container
          .read(documentSessionControllerProvider)
          .session!
          .pages;
      expect(
        pages.map((page) => page.enhancementMetadata.filter),
        everyElement(SessionEnhancementFilter.grayscale),
      );
      expect(pages.map((page) => page.originalImage.uri.toString()), [
        'file:///original-1.jpg',
        'file:///original-2.jpg',
        'file:///original-3.jpg',
      ]);
    },
  );

  test(
    'failed batch discards derivatives and leaves session unchanged',
    () async {
      final repository = _FakeEnhancementRepository(failOnOutputCall: 2);
      final container = _container(repository);
      addTearDown(container.dispose);
      await container
          .read(documentSessionControllerProvider.notifier)
          .startSession([_pageInput(1), _pageInput(2), _pageInput(3)]);
      final controller = container.read(
        imageEnhancementControllerProvider.notifier,
      );
      await controller.selectFilter(SessionEnhancementFilter.auto);

      final applied = await controller.applyToAllPages();

      expect(applied, isFalse);
      expect(repository.discarded, hasLength(1));
      expect(
        container
            .read(documentSessionControllerProvider)
            .session!
            .pages
            .map((page) => page.enhancementMetadata),
        everyElement(SessionEnhancementMetadata.original),
      );
    },
  );
}

ProviderContainer _container(_FakeEnhancementRepository repository) {
  final ids = _Ids();
  return ProviderContainer(
    overrides: [
      scanSessionRepositoryProvider.overrideWithValue(
        MemoryScanSessionRepository(),
      ),
      documentSessionIdFactoryProvider.overrideWithValue(ids.next),
      documentSessionClockProvider.overrideWithValue(
        () => DateTime.utc(2026, 7, 18),
      ),
      premiumAccessRepositoryProvider.overrideWithValue(
        StaticPremiumAccessRepository(premium: false),
      ),
      imageEnhancementRepositoryProvider.overrideWithValue(repository),
    ],
  );
}

NewSessionPage _pageInput(int value) {
  return NewSessionPage(
    originalImage: SessionImageReference(
      uri: Uri.parse('file:///original-$value.jpg'),
      width: 2400,
      height: 3200,
    ),
    processedImage: SessionImageReference(
      uri: Uri.parse('file:///processed-$value.jpg'),
      width: 2100,
      height: 2970,
    ),
    cropMetadata: SessionCropMetadata(
      corners: const [
        SessionCropPoint(x: 0.05, y: 0.05),
        SessionCropPoint(x: 0.95, y: 0.05),
        SessionCropPoint(x: 0.95, y: 0.95),
        SessionCropPoint(x: 0.05, y: 0.95),
      ],
      sourceQuarterTurns: 0,
    ),
  );
}

final class _Ids {
  var _value = 0;

  String next() {
    _value += 1;
    return 'id-$_value';
  }
}

final class _FakeEnhancementRepository implements ImageEnhancementRepository {
  _FakeEnhancementRepository({this.failOnOutputCall});

  final int? failOnOutputCall;
  final List<SessionImageReference> discarded = [];
  var _outputCalls = 0;
  var _concurrentOutputs = 0;
  var maximumConcurrentOutputs = 0;

  @override
  Future<void> commitOutput(SessionImageReference output) async {}

  @override
  void clearPreviewCache() {}

  @override
  Future<void> discardOutput(SessionImageReference output) async {
    discarded.add(output);
  }

  @override
  Future<ImageEnhancementOutput> renderOutput({
    required SessionImageReference source,
    required SessionEnhancementFilter filter,
    required SessionEnhancementParameters parameters,
  }) async {
    _outputCalls += 1;
    _concurrentOutputs += 1;
    maximumConcurrentOutputs = _concurrentOutputs > maximumConcurrentOutputs
        ? _concurrentOutputs
        : maximumConcurrentOutputs;
    await Future<void>.delayed(Duration.zero);
    _concurrentOutputs -= 1;
    if (_outputCalls == failOnOutputCall) {
      throw const ImageEnhancementFailure(
        kind: ImageEnhancementFailureKind.processingFailed,
        code: 'test_processing_failed',
      );
    }
    return ImageEnhancementOutput(
      image: SessionImageReference(
        uri: Uri.parse('file:///enhanced-$_outputCalls.jpg'),
        width: source.width,
        height: source.height,
      ),
      usedHardwareAcceleration: false,
    );
  }

  @override
  Future<ImageEnhancementPreview> renderPreview({
    required SessionImageReference source,
    required SessionEnhancementFilter filter,
    required SessionEnhancementParameters parameters,
    required int maximumDimension,
  }) async {
    return ImageEnhancementPreview(
      bytes: Uint8List.fromList([1, 2, 3]),
      usedHardwareAcceleration: false,
    );
  }
}
