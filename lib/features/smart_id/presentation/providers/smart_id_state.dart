import 'dart:typed_data';

import 'package:patram/features/document_session/domain/entities/session_image.dart';
import 'package:patram/features/scanner/domain/entities/prepared_page.dart';
import 'package:patram/features/smart_id/domain/entities/smart_id_document.dart';
import 'package:patram/features/smart_id/domain/entities/smart_id_failure.dart';
import 'package:patram/features/smart_id/domain/entities/smart_id_layout.dart';

/// User-visible Smart ID workflow phase.
enum SmartIdPhase {
  selectingType,
  awaitingFront,
  reviewing,
  loadingRecrop,
  recropping,
  previewingEnhancement,
  applyingEnhancement,
  composing,
  compositionReady,
  failed,
}

/// Immutable Riverpod state for the complete Smart ID workflow.
final class SmartIdState {
  /// Creates state.
  const SmartIdState({
    required this.phase,
    required this.session,
    required this.selectedSide,
    required this.recropDraft,
    required this.enhancementFilter,
    required this.enhancementPreviewBytes,
    required this.composition,
    required this.failure,
    required this.revision,
  });

  /// Creates an empty type-selection workflow.
  const SmartIdState.initial()
    : phase = SmartIdPhase.selectingType,
      session = null,
      selectedSide = SmartIdSide.front,
      recropDraft = null,
      enhancementFilter = SessionEnhancementFilter.original,
      enhancementPreviewBytes = null,
      composition = null,
      failure = null,
      revision = 0;

  /// Current workflow phase.
  final SmartIdPhase phase;

  /// Active Smart ID draft.
  final SmartIdSession? session;

  /// Side selected for review or editing.
  final SmartIdSide selectedSide;

  /// Original-preserving crop draft reused from the scanner module.
  final CropReviewDraft? recropDraft;

  /// Enhancement treatment selected for the active side.
  final SessionEnhancementFilter enhancementFilter;

  /// Bounded transient preview, never a stored source.
  final Uint8List? enhancementPreviewBytes;

  /// Current immutable A4 derivative, when layout is up to date.
  final SmartIdComposition? composition;

  /// Latest privacy-safe failure.
  final SmartIdFailure? failure;

  /// Monotonic presentation revision.
  final int revision;

  /// Whether an operation currently blocks conflicting edits.
  bool get isBusy {
    return phase == SmartIdPhase.loadingRecrop ||
        phase == SmartIdPhase.applyingEnhancement ||
        phase == SmartIdPhase.composing;
  }

  /// Capture selected by the user, if it exists.
  SmartIdSideCapture? get selectedCapture => session?.captureFor(selectedSide);

  /// Returns a copy with explicit nullable clearing controls.
  SmartIdState copyWith({
    SmartIdPhase? phase,
    SmartIdSession? session,
    bool clearSession = false,
    SmartIdSide? selectedSide,
    CropReviewDraft? recropDraft,
    bool clearRecropDraft = false,
    SessionEnhancementFilter? enhancementFilter,
    Uint8List? enhancementPreviewBytes,
    bool clearEnhancementPreview = false,
    SmartIdComposition? composition,
    bool clearComposition = false,
    SmartIdFailure? failure,
    bool clearFailure = false,
    int? revision,
  }) {
    return SmartIdState(
      phase: phase ?? this.phase,
      session: clearSession ? null : session ?? this.session,
      selectedSide: selectedSide ?? this.selectedSide,
      recropDraft: clearRecropDraft ? null : recropDraft ?? this.recropDraft,
      enhancementFilter: enhancementFilter ?? this.enhancementFilter,
      enhancementPreviewBytes: clearEnhancementPreview
          ? null
          : enhancementPreviewBytes ?? this.enhancementPreviewBytes,
      composition: clearComposition ? null : composition ?? this.composition,
      failure: clearFailure ? null : failure ?? this.failure,
      revision: revision ?? this.revision,
    );
  }
}
