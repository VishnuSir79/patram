import 'package:patram/features/document_session/domain/entities/document_session_failure.dart';
import 'package:patram/features/document_session/domain/entities/scan_session.dart';

/// Immutable presentation state for the active document session.
final class DocumentSessionState {
  /// Creates state.
  const DocumentSessionState({
    required this.session,
    required this.canUndo,
    required this.canRedo,
    required this.failure,
    required this.revision,
  });

  /// Creates empty state.
  const DocumentSessionState.empty()
    : session = null,
      canUndo = false,
      canRedo = false,
      failure = null,
      revision = 0;

  /// Active session, or null after a clear operation.
  final ScanSession? session;

  /// Whether the latest content operation can be reversed.
  final bool canUndo;

  /// Whether the latest undo can be reapplied.
  final bool canRedo;

  /// Last content-free operation failure.
  final DocumentSessionFailure? failure;

  /// Monotonic presentation revision.
  final int revision;

  /// Returns a copy.
  DocumentSessionState copyWith({
    ScanSession? session,
    bool clearSession = false,
    bool? canUndo,
    bool? canRedo,
    DocumentSessionFailure? failure,
    bool clearFailure = false,
    int? revision,
  }) {
    return DocumentSessionState(
      session: clearSession ? null : session ?? this.session,
      canUndo: canUndo ?? this.canUndo,
      canRedo: canRedo ?? this.canRedo,
      failure: clearFailure ? null : failure ?? this.failure,
      revision: revision ?? this.revision,
    );
  }
}

/// Review-only state retained independently from widget lifetimes.
final class SessionReviewUiState {
  /// Creates review UI state.
  const SessionReviewUiState({
    required this.thumbnailScrollOffset,
    required this.reorderInProgress,
  });

  /// Initial review state.
  const SessionReviewUiState.initial()
    : thumbnailScrollOffset = 0,
      reorderInProgress = false;

  /// Last horizontal thumbnail position.
  final double thumbnailScrollOffset;

  /// Whether a long-press reorder interaction is active.
  final bool reorderInProgress;
}
