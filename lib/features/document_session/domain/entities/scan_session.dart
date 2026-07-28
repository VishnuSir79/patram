import 'package:patram/features/document_session/domain/entities/session_page.dart';

/// Capture modes understood by the session domain.
enum ScanMode {
  /// Multi-page physical document capture.
  document,

  /// Reserved mode boundary for a future approved ID workflow.
  idCard,
}

/// Immutable ordered collection of pages awaiting a downstream pipeline.
final class ScanSession {
  /// Maximum number of pages available to Free documents.
  static const maximumPages = 25;

  /// Practical integer sentinel representing no commercial page limit.
  static const unlimitedPages = 0x7fffffff;

  /// Creates a validated scan session.
  ScanSession({
    required this.sessionId,
    required this.createdAt,
    required List<SessionPage> pages,
    required this.currentPageId,
    required this.scanMode,
    required this.coverPageId,
    this.pageLimit = maximumPages,
  }) : assert(pageLimit > 0 && pageLimit <= unlimitedPages),
       assert(pages.length <= pageLimit),
       assert(
         currentPageId == null ||
             pages.any((page) => page.pageId == currentPageId),
       ),
       assert(
         coverPageId == null || pages.any((page) => page.pageId == coverPageId),
       ),
       assert(pages.map((page) => page.pageId).toSet().length == pages.length),
       pages = List.unmodifiable(pages);

  /// Stable identity for draft persistence and future downstream handoff.
  final String sessionId;

  /// UTC creation time.
  final DateTime createdAt;

  /// Pages in user-approved order.
  final List<SessionPage> pages;

  /// Stable identity of the selected page.
  final String? currentPageId;

  /// Capture mode associated with the session.
  final ScanMode scanMode;

  /// Stable identity of the page used as the document cover.
  final String? coverPageId;

  /// Tier-derived page allowance captured with the session.
  final int pageLimit;

  /// Currently selected page, if the session is not empty.
  SessionPage? get currentPage {
    final selectedId = currentPageId;
    if (selectedId == null) {
      return null;
    }
    return pages.firstWhere((page) => page.pageId == selectedId);
  }

  /// Zero-based index of [currentPage].
  int get currentPageIndex {
    final selectedId = currentPageId;
    return selectedId == null
        ? -1
        : pages.indexWhere((page) => page.pageId == selectedId);
  }

  /// Whether another page can be added.
  bool get canAddPage => pages.length < pageLimit;

  /// Number of additional pages accepted by the session.
  int get remainingCapacity => pageLimit - pages.length;

  /// Returns a validated copy.
  ScanSession copyWith({
    List<SessionPage>? pages,
    String? currentPageId,
    bool clearCurrentPage = false,
    String? coverPageId,
    bool clearCoverPage = false,
  }) {
    return ScanSession(
      sessionId: sessionId,
      createdAt: createdAt,
      pages: pages ?? this.pages,
      currentPageId: clearCurrentPage
          ? null
          : currentPageId ?? this.currentPageId,
      scanMode: scanMode,
      coverPageId: clearCoverPage ? null : coverPageId ?? this.coverPageId,
      pageLimit: pageLimit,
    );
  }
}
