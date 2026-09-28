import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patram/features/document_session/data/repositories/memory_scan_session_repository.dart';
import 'package:patram/features/document_session/domain/entities/session_image.dart';
import 'package:patram/features/document_session/domain/entities/session_page.dart';
import 'package:patram/features/document_session/domain/repositories/session_image_repository.dart';
import 'package:patram/features/document_session/presentation/providers/document_session_provider.dart';
import 'package:patram/features/image_enhancement/domain/entities/image_enhancement_result.dart';
import 'package:patram/features/image_enhancement/domain/repositories/image_enhancement_repository.dart';
import 'package:patram/features/image_enhancement/presentation/providers/image_enhancement_provider.dart';
import 'package:patram/features/image_enhancement/presentation/widgets/image_enhancement_sheet.dart';
import 'package:patram/features/premium/presentation/providers/premium_provider.dart';

import '../premium/premium_test_doubles.dart';

void main() {
  testWidgets('previews, compares, and applies a filter with large text', (
    tester,
  ) async {
    final ids = _Ids();
    final container = ProviderContainer(
      overrides: [
        scanSessionRepositoryProvider.overrideWithValue(
          MemoryScanSessionRepository(),
        ),
        sessionImageRepositoryProvider.overrideWithValue(
          const _FakeSessionImageRepository(),
        ),
        imageEnhancementRepositoryProvider.overrideWithValue(
          _FakeEnhancementRepository(),
        ),
        documentSessionIdFactoryProvider.overrideWithValue(ids.next),
        premiumAccessRepositoryProvider.overrideWithValue(
          StaticPremiumAccessRepository(premium: false),
        ),
      ],
    );
    addTearDown(container.dispose);
    await container
        .read(documentSessionControllerProvider.notifier)
        .startSession([_pageInput(1), _pageInput(2)]);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2)),
            child: const Scaffold(body: ImageEnhancementSheet()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Enhance page 1'), findsOneWidget);
    expect(find.text('Original'), findsWidgets);
    expect(find.text('Auto'), findsOneWidget);
    expect(find.text('Magic Color'), findsOneWidget);
    expect(find.text('Black & White'), findsOneWidget);
    expect(find.text('Ultra'), findsOneWidget);

    await tester.tap(find.text('Magic Color'));
    await tester.pumpAndSettle();
    expect(
      container.read(imageEnhancementControllerProvider).selectedFilter,
      SessionEnhancementFilter.magicColor,
    );

    await tester.tap(find.text('Show original'));
    await tester.pump();
    expect(find.text('Before'), findsOneWidget);

    await tester.tap(find.text('Show enhanced'));
    await tester.ensureVisible(find.text('Apply to page'));
    await tester.tap(find.text('Apply to page'));
    await tester.pumpAndSettle();

    final currentPage = container
        .read(documentSessionControllerProvider)
        .session!
        .currentPage!;
    expect(
      currentPage.enhancementMetadata.filter,
      SessionEnhancementFilter.magicColor,
    );
    expect(currentPage.originalImage.uri, Uri.parse('file:///original-1.jpg'));
    expect(tester.takeException(), isNull);
  });
}

final class _FakeSessionImageRepository implements SessionImageRepository {
  const _FakeSessionImageRepository();

  @override
  void clearCache() {}

  @override
  Future<Uint8List> load(
    SessionImageReference image,
    SessionImageVariant variant,
  ) async {
    return _pixel;
  }
}

final class _FakeEnhancementRepository implements ImageEnhancementRepository {
  @override
  Future<void> commitOutput(SessionImageReference output) async {}

  @override
  void clearPreviewCache() {}

  @override
  Future<void> discardOutput(SessionImageReference output) async {}

  @override
  Future<ImageEnhancementOutput> renderOutput({
    required SessionImageReference source,
    required SessionEnhancementFilter filter,
    required SessionEnhancementParameters parameters,
  }) async {
    return ImageEnhancementOutput(
      image: SessionImageReference(
        uri: Uri.parse('file:///enhanced.jpg'),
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
      bytes: _pixel,
      usedHardwareAcceleration: false,
    );
  }
}

final Uint8List _pixel = Uint8List.fromList(
  base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
  ),
);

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
