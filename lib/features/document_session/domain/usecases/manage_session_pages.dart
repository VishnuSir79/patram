import 'package:patram/features/document_session/domain/entities/document_session_failure.dart';
import 'package:patram/features/document_session/domain/entities/scan_session.dart';
import 'package:patram/features/document_session/domain/entities/session_image.dart';
import 'package:patram/features/document_session/domain/entities/session_page.dart';

/// Adds one page and makes it current.
final class AddSessionPage {
  /// Creates the use case.
  const AddSessionPage();

  /// Adds [page] at the end of capture order.
  ScanSession call(ScanSession session, SessionPage page) {
    if (!session.canAddPage) {
      throw const DocumentSessionFailure(
        kind: DocumentSessionFailureKind.pageLimitReached,
        code: 'document_session_page_limit_reached',
      );
    }
    return session.copyWith(
      pages: [...session.pages, page],
      currentPageId: page.pageId,
      coverPageId: session.coverPageId ?? page.pageId,
    );
  }
}

/// Removes one page and selects the nearest remaining page.
final class RemoveSessionPage {
  /// Creates the use case.
  const RemoveSessionPage();

  /// Removes [pageId] without deleting immutable source assets.
  ScanSession call(ScanSession session, String pageId) {
    final index = _pageIndex(session, pageId);
    final pages = [...session.pages]..removeAt(index);
    if (pages.isEmpty) {
      return session.copyWith(
        pages: pages,
        clearCurrentPage: true,
        clearCoverPage: true,
      );
    }
    final selectedPageId = session.currentPageId == pageId
        ? pages[index.clamp(0, pages.length - 1)].pageId
        : session.currentPageId;
    final coverPageId = session.coverPageId == pageId
        ? pages.first.pageId
        : session.coverPageId;
    return session.copyWith(
      pages: pages,
      currentPageId: selectedPageId,
      coverPageId: coverPageId,
    );
  }
}

/// Creates a new page identity sharing immutable image assets.
final class DuplicateSessionPage {
  /// Creates the use case with an injected identity source.
  const DuplicateSessionPage(String Function() createId) : _createId = createId;

  final String Function() _createId;

  /// Inserts a duplicate directly after [pageId].
  ScanSession call(ScanSession session, String pageId) {
    if (!session.canAddPage) {
      throw const DocumentSessionFailure(
        kind: DocumentSessionFailureKind.pageLimitReached,
        code: 'document_session_page_limit_reached',
      );
    }
    final index = _pageIndex(session, pageId);
    final duplicate = session.pages[index].duplicate(_createId());
    final pages = [...session.pages]..insert(index + 1, duplicate);
    return session.copyWith(pages: pages, currentPageId: duplicate.pageId);
  }
}

/// Rotates one page counter-clockwise without changing its image files.
final class RotateSessionPageLeft {
  /// Creates the use case.
  const RotateSessionPageLeft();

  /// Rotates [pageId] left.
  ScanSession call(ScanSession session, String pageId) {
    return _replaceExisting(
      session,
      pageId,
      session.pages[_pageIndex(session, pageId)].rotateLeft(),
    );
  }
}

/// Rotates one page clockwise without changing its image files.
final class RotateSessionPageRight {
  /// Creates the use case.
  const RotateSessionPageRight();

  /// Rotates [pageId] right.
  ScanSession call(ScanSession session, String pageId) {
    return _replaceExisting(
      session,
      pageId,
      session.pages[_pageIndex(session, pageId)].rotateRight(),
    );
  }
}

/// Replaces one page while retaining its identity, position, and cover status.
final class ReplaceSessionPage {
  /// Creates the use case.
  const ReplaceSessionPage();

  /// Replaces the content of [pageId].
  ScanSession call(
    ScanSession session,
    String pageId,
    NewSessionPage replacement,
  ) {
    final current = session.pages[_pageIndex(session, pageId)];
    return _replaceExisting(session, pageId, current.replaceWith(replacement));
  }
}

/// Changes page order while preserving selection by stable identity.
final class ReorderSessionPages {
  /// Creates the use case.
  const ReorderSessionPages();

  /// Moves the page at [fromIndex] to final [toIndex].
  ScanSession call(ScanSession session, int fromIndex, int toIndex) {
    if (fromIndex < 0 ||
        fromIndex >= session.pages.length ||
        toIndex < 0 ||
        toIndex >= session.pages.length) {
      throw const DocumentSessionFailure(
        kind: DocumentSessionFailureKind.invalidReorder,
        code: 'document_session_invalid_reorder',
      );
    }
    if (fromIndex == toIndex) {
      return session;
    }
    final pages = [...session.pages];
    final page = pages.removeAt(fromIndex);
    pages.insert(toIndex, page);
    return session.copyWith(pages: pages);
  }
}

/// Changes the current page by stable identity.
final class SelectSessionPage {
  /// Creates the use case.
  const SelectSessionPage();

  /// Selects [pageId].
  ScanSession call(ScanSession session, String pageId) {
    _pageIndex(session, pageId);
    return session.copyWith(currentPageId: pageId);
  }
}

/// Selects the cover page without moving it.
final class SetSessionCoverPage {
  /// Creates the use case.
  const SetSessionCoverPage();

  /// Sets [pageId] as the cover.
  ScanSession call(ScanSession session, String pageId) {
    _pageIndex(session, pageId);
    return session.copyWith(coverPageId: pageId);
  }
}

/// Restores one page to its untouched source representation.
final class RestoreSessionPageOriginal {
  /// Creates the use case.
  const RestoreSessionPageOriginal();

  /// Clears crop, enhancement, and rotation metadata for [pageId].
  ScanSession call(ScanSession session, String pageId) {
    final current = session.pages[_pageIndex(session, pageId)];
    return _replaceExisting(session, pageId, current.restoreOriginal());
  }
}

/// Atomically approves enhancement metadata for one or more existing pages.
final class ApplySessionPageEnhancements {
  /// Creates the use case.
  const ApplySessionPageEnhancements();

  /// Replaces only the enhancement stage for every supplied page identity.
  ScanSession call(
    ScanSession session,
    Map<String, SessionEnhancementMetadata> enhancements,
  ) {
    if (enhancements.isEmpty) {
      return session;
    }
    for (final pageId in enhancements.keys) {
      _pageIndex(session, pageId);
    }
    final pages = session.pages
        .map((page) {
          final enhancement = enhancements[page.pageId];
          return enhancement == null ? page : page.withEnhancement(enhancement);
        })
        .toList(growable: false);
    return session.copyWith(pages: pages);
  }
}

int _pageIndex(ScanSession session, String pageId) {
  final index = session.pages.indexWhere((page) => page.pageId == pageId);
  if (index == -1) {
    throw const DocumentSessionFailure(
      kind: DocumentSessionFailureKind.missingPage,
      code: 'document_session_page_not_found',
    );
  }
  return index;
}

ScanSession _replaceExisting(
  ScanSession session,
  String pageId,
  SessionPage replacement,
) {
  final index = _pageIndex(session, pageId);
  final pages = [...session.pages]..[index] = replacement;
  return session.copyWith(pages: pages);
}
