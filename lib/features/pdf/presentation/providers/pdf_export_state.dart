import 'package:patram/features/pdf/domain/entities/pdf_export.dart';
import 'package:patram/features/pdf/domain/entities/pdf_failure.dart';

/// Presentation lifecycle for one user-attended PDF export.
enum PdfExportPhase {
  configuring,
  generating,
  cancelling,
  cancelled,
  failed,
  ready,
  handingOff,
  handedOff,
}

/// Immutable configuration, progress, result, and handoff state.
final class PdfExportState {
  /// Creates PDF export state.
  const PdfExportState({
    required this.phase,
    required this.sessionId,
    required this.configuration,
    required this.configurationLocked,
    required this.searchableAvailable,
    required this.totalPages,
    required this.completedPages,
    required this.currentPageIndex,
    required this.progress,
    required this.artifact,
    required this.metadata,
    required this.failure,
    required this.handoffKind,
    required this.revision,
  }) : assert(totalPages >= 0),
       assert(completedPages >= 0 && completedPages <= totalPages),
       assert(progress >= 0 && progress <= 1);

  /// Initial state before an approved session is supplied.
  const PdfExportState.initial()
    : phase = PdfExportPhase.configuring,
      sessionId = null,
      configuration = PdfExportConfiguration.defaults,
      configurationLocked = false,
      searchableAvailable = false,
      totalPages = 0,
      completedPages = 0,
      currentPageIndex = null,
      progress = 0,
      artifact = null,
      metadata = null,
      failure = null,
      handoffKind = null,
      revision = 0;

  /// Current export UI phase.
  final PdfExportPhase phase;

  /// Approved source session identity.
  final String? sessionId;

  /// Current user-controlled export settings.
  final PdfExportConfiguration configuration;

  /// Whether an upstream approved layout fixes the export settings.
  final bool configurationLocked;

  /// Whether every page has an existing reviewed OCR projection.
  final bool searchableAvailable;

  /// Number of approved pages.
  final int totalPages;

  /// Fully composed page count.
  final int completedPages;

  /// Zero-based page currently being processed.
  final int? currentPageIndex;

  /// Overall generation progress from zero to one.
  final double progress;

  /// Completed in-memory PDF awaiting handoff.
  final PdfArtifact? artifact;

  /// Separately stored non-content lifecycle metadata.
  final PdfExportMetadata? metadata;

  /// Recoverable generation or handoff failure.
  final PdfFailure? failure;

  /// Completed local handoff type.
  final PdfHandoffKind? handoffKind;

  /// Monotonic state-change revision.
  final int revision;

  /// Whether generation or a platform handoff is active.
  bool get isBusy {
    return phase == PdfExportPhase.generating ||
        phase == PdfExportPhase.cancelling ||
        phase == PdfExportPhase.handingOff;
  }

  /// One-based active page number.
  int? get currentPageNumber {
    final index = currentPageIndex;
    return index == null ? null : index + 1;
  }

  /// Returns a new immutable snapshot.
  PdfExportState copyWith({
    PdfExportPhase? phase,
    String? sessionId,
    PdfExportConfiguration? configuration,
    bool? configurationLocked,
    bool? searchableAvailable,
    int? totalPages,
    int? completedPages,
    int? currentPageIndex,
    bool clearCurrentPage = false,
    double? progress,
    PdfArtifact? artifact,
    bool clearArtifact = false,
    PdfExportMetadata? metadata,
    bool clearMetadata = false,
    PdfFailure? failure,
    bool clearFailure = false,
    PdfHandoffKind? handoffKind,
    bool clearHandoff = false,
    int? revision,
  }) {
    return PdfExportState(
      phase: phase ?? this.phase,
      sessionId: sessionId ?? this.sessionId,
      configuration: configuration ?? this.configuration,
      configurationLocked: configurationLocked ?? this.configurationLocked,
      searchableAvailable: searchableAvailable ?? this.searchableAvailable,
      totalPages: totalPages ?? this.totalPages,
      completedPages: completedPages ?? this.completedPages,
      currentPageIndex: clearCurrentPage
          ? null
          : currentPageIndex ?? this.currentPageIndex,
      progress: progress ?? this.progress,
      artifact: clearArtifact ? null : artifact ?? this.artifact,
      metadata: clearMetadata ? null : metadata ?? this.metadata,
      failure: clearFailure ? null : failure ?? this.failure,
      handoffKind: clearHandoff ? null : handoffKind ?? this.handoffKind,
      revision: revision ?? this.revision,
    );
  }
}
