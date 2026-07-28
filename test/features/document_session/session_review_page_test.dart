import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patram/features/document_session/data/repositories/memory_scan_session_repository.dart';
import 'package:patram/features/document_session/domain/entities/scan_session.dart';
import 'package:patram/features/document_session/domain/entities/session_image.dart';
import 'package:patram/features/document_session/domain/entities/session_page.dart';
import 'package:patram/features/document_session/domain/repositories/session_image_repository.dart';
import 'package:patram/features/document_session/presentation/pages/session_review_page.dart';
import 'package:patram/features/document_session/presentation/providers/document_session_provider.dart';
import 'package:patram/features/premium/domain/entities/premium_entitlement.dart';
import 'package:patram/features/premium/presentation/providers/premium_provider.dart';

import '../premium/premium_test_doubles.dart';

void main() {
  testWidgets('reviews, selects, rotates, undoes, and continues pages', (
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
        documentSessionIdFactoryProvider.overrideWithValue(ids.next),
        documentSessionClockProvider.overrideWithValue(
          () => DateTime.utc(2026, 7, 18),
        ),
        premiumAccessRepositoryProvider.overrideWithValue(
          StaticPremiumAccessRepository(premium: false),
        ),
        premiumEntitlementProvider.overrideWithValue(
          const PremiumEntitlement.free(),
        ),
      ],
    );
    addTearDown(container.dispose);
    await container
        .read(documentSessionControllerProvider.notifier)
        .startSession([_pageInput(1), _pageInput(2)]);
    ScanSession? continuedSession;

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: SessionReviewPage(
            onAddPage: () {},
            onContinue: (session) => continuedSession = session,
            onReplacePage: () {},
            onUpgrade: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Review Pages'), findsOneWidget);
    expect(find.text('Page 1 of 2'), findsOneWidget);
    expect(find.text('Add Page'), findsOneWidget);
    expect(find.text('Continue'), findsOneWidget);

    await tester.tap(find.text('Enhance'));
    await tester.pumpAndSettle();
    expect(find.text('Enhance page 1'), findsOneWidget);
    await tester.tap(find.byTooltip('Close enhancement editor'));
    await tester.pumpAndSettle();

    await tester.tap(find.bySemanticsLabel('Page 2 of 2'));
    await tester.pumpAndSettle();
    expect(
      container.read(documentSessionControllerProvider).session?.currentPageId,
      'id-2',
    );

    await tester.tap(find.text('Rotate right'));
    await tester.pumpAndSettle();
    expect(
      container
          .read(documentSessionControllerProvider)
          .session
          ?.currentPage
          ?.rotationMetadata
          .quarterTurns,
      1,
    );

    await tester.tap(find.byTooltip('Undo page change'));
    await tester.pumpAndSettle();
    expect(
      container
          .read(documentSessionControllerProvider)
          .session
          ?.currentPage
          ?.rotationMetadata
          .quarterTurns,
      0,
    );

    await tester.tap(find.text('Continue'));
    expect(continuedSession?.pages, hasLength(2));
  });

  testWidgets('supports large text without layout overflow', (tester) async {
    final container = ProviderContainer(
      overrides: [
        sessionImageRepositoryProvider.overrideWithValue(
          const _FakeSessionImageRepository(),
        ),
        documentSessionIdFactoryProvider.overrideWithValue(_Ids().next),
        premiumAccessRepositoryProvider.overrideWithValue(
          StaticPremiumAccessRepository(premium: false),
        ),
        premiumEntitlementProvider.overrideWithValue(
          const PremiumEntitlement.free(),
        ),
      ],
    );
    addTearDown(container.dispose);
    await container
        .read(documentSessionControllerProvider.notifier)
        .startSession([_pageInput(1)]);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2)),
            child: SessionReviewPage(
              onAddPage: () {},
              onContinue: (_) {},
              onReplacePage: () {},
              onUpgrade: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets('lazily requests only visible images in a 25-page session', (
    tester,
  ) async {
    final imageRepository = _CountingSessionImageRepository();
    final container = ProviderContainer(
      overrides: [
        sessionImageRepositoryProvider.overrideWithValue(imageRepository),
        documentSessionIdFactoryProvider.overrideWithValue(_Ids().next),
        premiumAccessRepositoryProvider.overrideWithValue(
          StaticPremiumAccessRepository(premium: false),
        ),
        premiumEntitlementProvider.overrideWithValue(
          const PremiumEntitlement.free(),
        ),
      ],
    );
    addTearDown(container.dispose);
    await container
        .read(documentSessionControllerProvider.notifier)
        .startSession(List.generate(ScanSession.maximumPages, _pageInput));

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: SessionReviewPage(
            onAddPage: () {},
            onContinue: (_) {},
            onReplacePage: () {},
            onUpgrade: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      container.read(documentSessionControllerProvider).session?.pages,
      hasLength(ScanSession.maximumPages),
    );
    expect(imageRepository.loadInvocations, greaterThan(0));
    expect(imageRepository.loadInvocations, lessThan(ScanSession.maximumPages));
  });
}

final class _Ids {
  var _value = 0;

  String next() {
    _value += 1;
    return 'id-$_value';
  }
}

final class _FakeSessionImageRepository implements SessionImageRepository {
  const _FakeSessionImageRepository();

  static final Uint8List _pixel = Uint8List.fromList(
    base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
    ),
  );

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

final class _CountingSessionImageRepository implements SessionImageRepository {
  int loadInvocations = 0;

  @override
  void clearCache() {}

  @override
  Future<Uint8List> load(
    SessionImageReference image,
    SessionImageVariant variant,
  ) async {
    loadInvocations += 1;
    return _FakeSessionImageRepository._pixel;
  }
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
