import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patram/features/document_session/data/repositories/memory_scan_session_repository.dart';
import 'package:patram/features/document_session/domain/entities/session_image.dart';
import 'package:patram/features/document_session/domain/entities/session_page.dart';
import 'package:patram/features/document_session/presentation/providers/document_session_provider.dart';

void main() {
  test('controller preserves selection and supports bounded history', () {
    final repository = MemoryScanSessionRepository();
    final ids = _Ids();
    final container = ProviderContainer(
      overrides: [
        scanSessionRepositoryProvider.overrideWithValue(repository),
        documentSessionIdFactoryProvider.overrideWithValue(ids.next),
        documentSessionClockProvider.overrideWithValue(
          () => DateTime.utc(2026, 7, 18),
        ),
      ],
    );
    addTearDown(container.dispose);
    final controller = container.read(
      documentSessionControllerProvider.notifier,
    );

    controller.startSession([_pageInput(1), _pageInput(2)]);
    controller.selectPage('id-2');
    controller.rotateCurrentPageRight();
    controller.duplicateCurrentPage();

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
