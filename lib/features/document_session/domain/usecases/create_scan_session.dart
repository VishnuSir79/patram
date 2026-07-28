import 'package:patram/features/document_session/domain/entities/document_session_failure.dart';
import 'package:patram/features/document_session/domain/entities/scan_session.dart';
import 'package:patram/features/document_session/domain/entities/session_page.dart';

/// Creates a validated session from scanner-approved page inputs.
final class CreateScanSession {
  /// Creates the use case with injected identity, clock, and page identity.
  const CreateScanSession(this._createId, this._clock);

  final String Function() _createId;
  final DateTime Function() _clock;

  /// Creates a new session and selects its first page.
  ScanSession call({
    required List<NewSessionPage> pages,
    ScanMode scanMode = ScanMode.document,
    int pageLimit = ScanSession.maximumPages,
  }) {
    if (pageLimit <= 0 ||
        pageLimit > ScanSession.unlimitedPages ||
        pages.length > pageLimit) {
      throw const DocumentSessionFailure(
        kind: DocumentSessionFailureKind.pageLimitReached,
        code: 'document_session_page_limit_reached',
      );
    }
    final sessionPages = pages
        .map(
          (input) => SessionPage.fromInput(pageId: _createId(), input: input),
        )
        .toList(growable: false);
    final firstPageId = sessionPages.firstOrNull?.pageId;
    return ScanSession(
      sessionId: _createId(),
      createdAt: _clock().toUtc(),
      pages: sessionPages,
      currentPageId: firstPageId,
      scanMode: scanMode,
      coverPageId: firstPageId,
      pageLimit: pageLimit,
    );
  }
}
