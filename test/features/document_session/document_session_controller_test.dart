import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patram/features/document_session/data/repositories/memory_scan_session_repository.dart';
import 'package:patram/features/document_session/domain/entities/document_session_failure.dart';
import 'package:patram/features/document_session/domain/entities/scan_session.dart';
import 'package:patram/features/document_session/domain/entities/session_image.dart';
import 'package:patram/features/document_session/domain/entities/session_page.dart';
import 'package:patram/features/document_session/domain/repositories/scan_session_recovery_repository.dart';
import 'package:patram/features/document_session/presentation/providers/document_session_provider.dart';
import 'package:patram/features/premium/presentation/providers/premium_provider.dart';

import '../premium/premium_test_doubles.dart';

void main() {
  test('controller preserves selection and supports bounded history', () async {
    final repository = MemoryScanSessionRepository();
    final ids = _Ids();
    final container = ProviderContainer(
      overrides: [
        scanSessionRepositoryProvider.overrideWithValue(repository),
        documentSessionIdFactoryProvider.overrideWithValue(ids.next),
        documentSessionClockProvider.overrideWithValue(
          () => DateTime.utc(2026, 7, 18),
        ),
        premiumAccessRepositoryProvider.overrideWithValue(
          StaticPremiumAccessRepository(premium: true),
        ),
      ],
    );
    addTearDown(container.dispose);
    final controller = container.read(
      documentSessionControllerProvider.notifier,
    );

    await controller.startSession([_pageInput(1), _pageInput(2)]);
    controller.selectPage('id-2');
    controller.rotateCurrentPageRight();
    await controller.duplicateCurrentPage();

    var state = container.read(documentSessionControllerProvider);
    expect(state.session?.currentPageId, 'id-4');
    expect(state.session?.pages, hasLength(3));
    expect(repository.readActive()?.currentPageId, 'id-4');

    controller.undo();
    state = container.read(documentSessionControllerProvider);
    expect(state.session?.pages, hasLength(2));
    expect(state.session?.currentPageId, 'id-2');
    expect(state.canRedo, isTrue);

    controller.redo();
    expect(
      container.read(documentSessionControllerProvider).session?.pages,
      hasLength(3),
    );

    controller.clearSession();
    expect(container.read(documentSessionControllerProvider).session, isNull);
    controller.undo();
    expect(
      container.read(documentSessionControllerProvider).session?.pages,
      hasLength(3),
    );
  });

  test(
    'watched dependency rebuild preserves the controller for scan handoff',
    () async {
      final recovery = _RecoveryRepository(null);
      final container = ProviderContainer(
        overrides: [
          scanSessionRecoveryRepositoryProvider.overrideWithValue(recovery),
          premiumAccessRepositoryProvider.overrideWithValue(
            StaticPremiumAccessRepository(premium: false),
          ),
        ],
      );
      addTearDown(container.dispose);
      final subscription = container.listen(
        documentSessionControllerProvider,
        (_, _) {},
        fireImmediately: true,
      );
      addTearDown(subscription.close);
      final controller = container.read(
        documentSessionControllerProvider.notifier,
      );

      container.invalidate(scanSessionRepositoryProvider);
      await container.pump();

      expect(
        container.read(documentSessionControllerProvider.notifier),
        same(controller),
      );
      await controller.startSession([_pageInput(1)]);

      final repository =
          container.read(scanSessionRepositoryProvider)
              as MemoryScanSessionRepository;
      expect(repository.readActive()?.pages, hasLength(1));
      expect(
        container.read(documentSessionControllerProvider).session?.pages,
        hasLength(1),
      );
    },
  );

  test(
    'review viewport state survives provider listeners and navigation gaps',
    () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final controller = container.read(
        sessionReviewUiControllerProvider.notifier,
      );

      controller.setThumbnailScrollOffset(312);
      controller.setReorderInProgress(true);

      final state = container.read(sessionReviewUiControllerProvider);
      expect(state.thumbnailScrollOffset, 312);
      expect(state.reorderInProgress, isTrue);
    },
  );

  test('Free cannot exceed 25 pages or use Premium page editing', () async {
    final repository = MemoryScanSessionRepository();
    final access = StaticPremiumAccessRepository(premium: false);
    final container = ProviderContainer(
      overrides: [
        scanSessionRepositoryProvider.overrideWithValue(repository),
        documentSessionIdFactoryProvider.overrideWithValue(_Ids().next),
        premiumAccessRepositoryProvider.overrideWithValue(access),
      ],
    );
    addTearDown(container.dispose);
    final controller = container.read(
      documentSessionControllerProvider.notifier,
    );

    await controller.startSession([
      _pageInput(1),
      _pageInput(2),
    ], pageLimit: ScanSession.unlimitedPages);
    expect(
      container.read(documentSessionControllerProvider).failure?.kind,
      DocumentSessionFailureKind.premiumRequired,
    );

    await controller.startSession([_pageInput(1), _pageInput(2)]);
    await controller.removeCurrentPage();
    await controller.duplicateCurrentPage();
    await controller.replaceCurrentPage(_pageInput(3));

    final state = container.read(documentSessionControllerProvider);
    expect(state.session?.pages, hasLength(2));
    expect(state.failure?.kind, DocumentSessionFailureKind.premiumRequired);
  });

  test('verified Premium can create a document beyond 25 pages', () async {
    final container = ProviderContainer(
      overrides: [
        scanSessionRepositoryProvider.overrideWithValue(
          MemoryScanSessionRepository(),
        ),
        documentSessionIdFactoryProvider.overrideWithValue(_Ids().next),
        premiumAccessRepositoryProvider.overrideWithValue(
          StaticPremiumAccessRepository(premium: true),
        ),
      ],
    );
    addTearDown(container.dispose);

    await container
        .read(documentSessionControllerProvider.notifier)
        .startSession(
          List.generate(26, _pageInput),
          pageLimit: ScanSession.unlimitedPages,
        );

    final session = container.read(documentSessionControllerProvider).session;
    expect(session?.pages, hasLength(26));
    expect(session?.pageLimit, ScanSession.unlimitedPages);
  });

  test('continue barrier waits for the latest page edits to persist', () async {
    final recovery = _RecordingRecoveryRepository();
    final container = ProviderContainer(
      overrides: [
        scanSessionRepositoryProvider.overrideWithValue(
          MemoryScanSessionRepository(),
        ),
        scanSessionRecoveryRepositoryProvider.overrideWithValue(recovery),
        documentSessionIdFactoryProvider.overrideWithValue(_Ids().next),
        premiumAccessRepositoryProvider.overrideWithValue(
          StaticPremiumAccessRepository(premium: false),
        ),
      ],
    );
    addTearDown(container.dispose);
    final controller = container.read(
      documentSessionControllerProvider.notifier,
    );

    await controller.startSession([_pageInput(1)]);
    controller.rotateCurrentPageRight();
    final persisted = await controller.persistCurrentSession();

    expect(persisted.pages.single.rotationMetadata.quarterTurns, 1);
    expect(recovery.saved.last.pages.single.rotationMetadata.quarterTurns, 1);
    expect(recovery.overlappingSave, isFalse);
  });

  test('restores the active document session after process death', () async {
    final page = SessionPage.fromInput(
      pageId: 'recovered-page',
      input: _pageInput(1),
    );
    final recovered = ScanSession(
      sessionId: 'recovered-session',
      createdAt: DateTime.utc(2026, 7, 25),
      pages: [page],
      currentPageId: page.pageId,
      scanMode: ScanMode.document,
      coverPageId: page.pageId,
    );
    final container = ProviderContainer(
      overrides: [
        scanSessionRepositoryProvider.overrideWithValue(
          MemoryScanSessionRepository(),
        ),
        scanSessionRecoveryRepositoryProvider.overrideWithValue(
          _RecoveryRepository(recovered),
        ),
        premiumAccessRepositoryProvider.overrideWithValue(
          StaticPremiumAccessRepository(premium: false),
        ),
      ],
    );
    addTearDown(container.dispose);
    container.read(documentSessionControllerProvider);

    for (var attempt = 0; attempt < 20; attempt += 1) {
      if (container.read(documentSessionControllerProvider).session != null) {
        break;
      }
      await Future<void>.delayed(Duration.zero);
    }

    final state = container.read(documentSessionControllerProvider);
    expect(state.session?.sessionId, 'recovered-session');
    expect(state.session?.currentPageId, 'recovered-page');
  });
}

final class _RecoveryRepository implements ScanSessionRecoveryRepository {
  const _RecoveryRepository(this.session);

  final ScanSession? session;

  @override
  Future<void> clear() async {}

  @override
  Future<ScanSession?> read() async => session;

  @override
  Future<void> save(ScanSession session) async {}

  @override
  Future<ScanSession> secureImages(ScanSession session) async => session;
}

final class _RecordingRecoveryRepository
    implements ScanSessionRecoveryRepository {
  final saved = <ScanSession>[];
  var _saving = false;
  var overlappingSave = false;

  @override
  Future<void> clear() async {}

  @override
  Future<ScanSession?> read() async => null;

  @override
  Future<void> save(ScanSession session) async {
    if (_saving) {
      overlappingSave = true;
    }
    _saving = true;
    await Future<void>.delayed(const Duration(milliseconds: 2));
    saved.add(session);
    _saving = false;
  }

  @override
  Future<ScanSession> secureImages(ScanSession session) async => session;
}

final class _Ids {
  var _value = 0;

  String next() {
    _value += 1;
    return 'id-$_value';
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
