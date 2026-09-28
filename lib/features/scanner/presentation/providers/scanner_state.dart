import 'package:patram/features/scanner/domain/entities/document_detection.dart';
import 'package:patram/features/scanner/domain/entities/prepared_page.dart';
import 'package:patram/features/scanner/domain/entities/scanner_controls.dart';
import 'package:patram/features/scanner/domain/entities/scanner_failure.dart';
import 'package:patram/features/scanner/domain/entities/scanner_session.dart';

/// Current application-level phase of the scanner workflow.
enum ScannerStatus {
  initializing,
  ready,
  capturing,
  importing,
  processing,
  reviewingCrop,
  confirmingCrop,
  pageLimitReached,
  suspended,
  error,
  completed,
}

/// Immutable scanner state consumed by presentation widgets.
final class ScannerState {
  /// Creates scanner state.
  const ScannerState({
    required this.status,
    required this.previewRevision,
    required this.batch,
    this.session,
    this.liveDetection,
    this.autoCaptureCountdown,
    this.cropDraft,
    this.focusPoint,
    this.failure,
  });

  /// Creates the state used before camera initialization finishes.
  ScannerState.initial({int maximumPages = ScanBatch.absoluteMaximumPages})
    : status = ScannerStatus.initializing,
      previewRevision = 0,
      batch = ScanBatch.empty(maximumPages: maximumPages),
      session = null,
      liveDetection = null,
      autoCaptureCountdown = null,
      cropDraft = null,
      focusPoint = null,
      failure = null;

  /// Current scanner phase.
  final ScannerStatus status;

  /// Active camera capabilities, when initialized.
  final ScannerSession? session;

  /// Most recent stabilized live boundary proposal.
  final DocumentDetection? liveDetection;

  /// Seconds remaining before a stable document is captured automatically.
  ///
  /// A null value means that the live document is not stable enough yet.
  final int? autoCaptureCountdown;

  /// Original-preserving manual crop state.
  final CropReviewDraft? cropDraft;

  /// Ordered perspective-corrected pages in this session.
  final ScanBatch batch;

  /// Most recent normalized focus point selected by the user.
  final ScannerFocusPoint? focusPoint;

  /// Latest sanitized operation failure.
  final ScannerFailure? failure;

  /// Monotonic value used to reacquire the plugin preview controller.
  final int previewRevision;

  /// Whether camera controls can currently accept input.
  bool get controlsEnabled {
    return status == ScannerStatus.ready && session != null && batch.canAddPage;
  }

  /// Whether the user can explicitly continue with the current pages.
  bool get canFinish => batch.pages.isNotEmpty;

  /// Returns a copy with explicitly updated nullable values.
  ScannerState copyWith({
    ScannerStatus? status,
    Object? session = _unchanged,
    Object? liveDetection = _unchanged,
    Object? autoCaptureCountdown = _unchanged,
    Object? cropDraft = _unchanged,
    ScanBatch? batch,
    Object? focusPoint = _unchanged,
    Object? failure = _unchanged,
    int? previewRevision,
  }) {
    return ScannerState(
      status: status ?? this.status,
      session: session == _unchanged
          ? this.session
          : session as ScannerSession?,
      liveDetection: liveDetection == _unchanged
          ? this.liveDetection
          : liveDetection as DocumentDetection?,
      autoCaptureCountdown: autoCaptureCountdown == _unchanged
          ? this.autoCaptureCountdown
          : autoCaptureCountdown as int?,
      cropDraft: cropDraft == _unchanged
          ? this.cropDraft
          : cropDraft as CropReviewDraft?,
      batch: batch ?? this.batch,
      focusPoint: focusPoint == _unchanged
          ? this.focusPoint
          : focusPoint as ScannerFocusPoint?,
      failure: failure == _unchanged
          ? this.failure
          : failure as ScannerFailure?,
      previewRevision: previewRevision ?? this.previewRevision,
    );
  }
}

const _unchanged = Object();
