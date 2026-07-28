import 'dart:collection';

import 'package:patram/features/ocr/domain/entities/ocr_document.dart';
import 'package:patram/features/ocr/domain/entities/ocr_failure.dart';

/// Lifecycle states for a page-ordered OCR queue.
enum OcrQueueStatus {
  /// No OCR session has been prepared.
  idle,

  /// Pages are being recognized sequentially in the background.
  running,

  /// Cancellation has been requested for the active page.
  cancelling,

  /// Recognition stopped before all pages completed.
  cancelled,

  /// One or more pages require a retry.
  needsRetry,

  /// Every page has separately stored OCR text.
  success,
}

/// A failed or cancelled page retained for targeted retry.
final class OcrPageIssue {
  /// Creates a page issue.
  const OcrPageIssue({
    required this.pageId,
    required this.pageIndex,
    required this.failure,
  });

  /// Stable page identity.
  final String pageId;

  /// Zero-based position in the approved document order.
  final int pageIndex;

  /// Privacy-safe failure details.
  final OcrFailure failure;
}

/// Immutable OCR queue and result state retained by Riverpod.
final class OcrState {
  /// Creates queue state.
  OcrState({
    required this.status,
    required this.document,
    required this.totalPages,
    required this.completedPages,
    required this.currentPageIndex,
    required this.currentPageId,
    required List<OcrPageIssue> issues,
    required this.revision,
    this.blockingFailure,
  }) : assert(totalPages >= 0),
       assert(completedPages >= 0 && completedPages <= totalPages),
       assert(
         currentPageIndex == null ||
             (currentPageIndex >= 0 && currentPageIndex < totalPages),
       ),
       issues = UnmodifiableListView(List.of(issues));

  /// Initial state before a session starts.
  OcrState.initial()
    : status = OcrQueueStatus.idle,
      document = null,
      totalPages = 0,
      completedPages = 0,
      currentPageIndex = null,
      currentPageId = null,
      issues = UnmodifiableListView(const []),
      blockingFailure = null,
      revision = 0;

  /// Current queue lifecycle.
  final OcrQueueStatus status;

  /// Latest separately stored OCR document snapshot.
  final OcrDocument? document;

  /// Number of approved source pages.
  final int totalPages;

  /// Number of pages completed in the current full/retry pass.
  final int completedPages;

  /// Zero-based source index currently being recognized.
  final int? currentPageIndex;

  /// Stable identity of the active page.
  final String? currentPageId;

  /// Pages requiring targeted retry.
  final List<OcrPageIssue> issues;

  final OcrFailure? blockingFailure;

  /// Monotonic value for state-change observation.
  final int revision;

  /// Overall progress from zero to one.
  double get progress {
    if (totalPages == 0) {
      return status == OcrQueueStatus.success ? 1 : 0;
    }
    return completedPages / totalPages;
  }

  /// Human-readable one-based active page number.
  int? get currentPageNumber {
    final index = currentPageIndex;
    return index == null ? null : index + 1;
  }

  /// Whether a queue operation is currently active.
  bool get isProcessing {
    return status == OcrQueueStatus.running ||
        status == OcrQueueStatus.cancelling;
  }

  /// Returns a new immutable snapshot.
  OcrState copyWith({
    OcrQueueStatus? status,
    OcrDocument? document,
    int? totalPages,
    int? completedPages,
    int? currentPageIndex,
    bool clearCurrentPage = false,
    String? currentPageId,
    List<OcrPageIssue>? issues,
    OcrFailure? blockingFailure,
    bool clearBlockingFailure = false,
    int? revision,
  }) {
    return OcrState(
      status: status ?? this.status,
      document: document ?? this.document,
      totalPages: totalPages ?? this.totalPages,
      completedPages: completedPages ?? this.completedPages,
      currentPageIndex: clearCurrentPage
          ? null
          : currentPageIndex ?? this.currentPageIndex,
      currentPageId: clearCurrentPage
          ? null
          : currentPageId ?? this.currentPageId,
      issues: issues ?? this.issues,
      blockingFailure: clearBlockingFailure
          ? null
          : blockingFailure ?? this.blockingFailure,
      revision: revision ?? this.revision,
    );
  }
}
