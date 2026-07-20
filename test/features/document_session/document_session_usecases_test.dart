import 'package:flutter_test/flutter_test.dart';
import 'package:patram/features/document_session/data/repositories/memory_scan_session_repository.dart';
import 'package:patram/features/document_session/domain/entities/document_session_failure.dart';
import 'package:patram/features/document_session/domain/entities/scan_session.dart';
import 'package:patram/features/document_session/domain/entities/session_image.dart';
import 'package:patram/features/document_session/domain/entities/session_page.dart';
import 'package:patram/features/document_session/domain/usecases/clear_scan_session.dart';
import 'package:patram/features/document_session/domain/usecases/create_scan_session.dart';
import 'package:patram/features/document_session/domain/usecases/manage_session_pages.dart';

void main() {
  test('creates a session with stable selection, cover, and provenance', () {
    final ids = _Ids();
    final session = CreateScanSession(ids.next, _clock)(
      pages: [_pageInput(1), _pageInput(2)],
    );

    expect(session.sessionId, 'id-3');
    expect(session.pages.map((page) => page.pageId), ['id-1', 'id-2']);
    expect(session.currentPageId, 'id-1');
    expect(session.coverPageId, 'id-1');
    expect(session.currentPage?.originalImage.uri, _originalUri(1));
    expect(session.currentPage?.processedImage?.uri, _processedUri(1));
  });

  test(
    'page operations remain reversible and preserve immutable originals',
    () {
      final ids = _Ids();
      var session = CreateScanSession(ids.next, _clock)(
        pages: [_pageInput(1), _pageInput(2), _pageInput(3)],
      );
      final original = session.pages.first.originalImage;

      session = const RotateSessionPageRight()(session, 'id-1');
      session = const RotateSessionPageLeft()(session, 'id-1');
      expect(
        session.pages.first.rotationMetadata,
        SessionRotationMetadata.none,
      );
      expect(session.pages.first.originalImage, original);

      session = DuplicateSessionPage(ids.next)(session, 'id-1');
      expect(session.pages, hasLength(4));
      expect(session.pages[1].pageId, 'id-5');
      expect(session.pages[1].originalImage, original);
      expect(session.currentPageId, 'id-5');

      session = const ReorderSessionPages()(session, 1, 3);
      expect(session.pages.last.pageId, 'id-5');
      expect(session.currentPageId, 'id-5');

      session = const SetSessionCoverPage()(session, 'id-3');
      expect(session.coverPageId, 'id-3');

      session = const RestoreSessionPageOriginal()(session, 'id-1');
      expect(session.pages.first.processedImage, isNull);
      expect(session.pages.first.cropMetadata, isNull);
      expect(session.pages.first.originalImage, original);

      session = const RemoveSessionPage()(session, 'id-3');
      expect(session.pages.map((page) => page.pageId), isNot(contains('id-3')));
      expect(session.coverPageId, session.pages.first.pageId);
    },
  );

  test('replace retains page identity, order, selection, and cover', () {
    final ids = _Ids();
    var session = CreateScanSession(ids.next, _clock)(pages: [_pageInput(1)]);

    session = const ReplaceSessionPage()(session, 'id-1', _pageInput(9));

    expect(session.pages.single.pageId, 'id-1');
    expect(session.currentPageId, 'id-1');
    expect(session.coverPageId, 'id-1');
    expect(session.pages.single.originalImage.uri, _originalUri(9));
  });

  test('enforces the 25-page boundary before allocating page identities', () {
    final ids = _Ids();
    final inputs = List.generate(
      ScanSession.maximumPages + 1,
      (index) => _pageInput(index),
    );

    expect(
      () => CreateScanSession(ids.next, _clock)(pages: inputs),
      throwsA(
        isA<DocumentSessionFailure>().having(
          (failure) => failure.kind,
          'kind',
          DocumentSessionFailureKind.pageLimitReached,
        ),
      ),
    );
  });

  test('clear use case removes only the active snapshot', () {
    final repository = MemoryScanSessionRepository();
    final ids = _Ids();
    final session = CreateScanSession(ids.next, _clock)(pages: [_pageInput(1)]);
    repository.saveActive(session);

    ClearScanSession(repository)();

    expect(repository.readActive(), isNull);
    expect(session.pages.single.originalImage.uri, _originalUri(1));
  });
}

final class _Ids {
  var _value = 0;

  String next() {
    _value += 1;
    return 'id-$_value';
  }
}

DateTime _clock() => DateTime.utc(2026, 7, 18);

NewSessionPage _pageInput(int value) {
  return NewSessionPage(
    originalImage: SessionImageReference(
      uri: _originalUri(value),
      width: 2400,
      height: 3200,
    ),
    processedImage: SessionImageReference(
      uri: _processedUri(value),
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

Uri _originalUri(int value) => Uri.parse('file:///original-$value.jpg');

Uri _processedUri(int value) => Uri.parse('file:///processed-$value.jpg');
