import 'dart:typed_data';

import 'package:patram/features/document_session/domain/entities/session_image.dart';
import 'package:patram/features/image_enhancement/domain/entities/image_enhancement_failure.dart';

/// Current enhancement operation phase.
enum ImageEnhancementStatus {
  idle,
  renderingPreview,
  applyingCurrent,
  applyingAll,
}

/// Immutable editor state for the selected session page.
final class ImageEnhancementState {
  /// Creates state.
  const ImageEnhancementState({
    required this.pageId,
    required this.selectedFilter,
    required this.previewBytes,
    required this.isShowingOriginal,
    required this.status,
    required this.completedOutputs,
    required this.totalOutputs,
    required this.usedHardwareAcceleration,
    required this.failure,
  });

  /// Creates idle state for a selected page.
  const ImageEnhancementState.initial({
    required String? pageId,
    required SessionEnhancementFilter selectedFilter,
  }) : this(
         pageId: pageId,
         selectedFilter: selectedFilter,
         previewBytes: null,
         isShowingOriginal: false,
         status: ImageEnhancementStatus.idle,
         completedOutputs: 0,
         totalOutputs: 0,
         usedHardwareAcceleration: false,
         failure: null,
       );

  /// Stable identity of the page being edited.
  final String? pageId;

  /// Currently previewed filter.
  final SessionEnhancementFilter selectedFilter;

  /// Bounded transient preview, never persisted in session state.
  final Uint8List? previewBytes;

  /// Whether the press-and-hold comparison is displaying the input image.
  final bool isShowingOriginal;

  /// Current asynchronous operation.
  final ImageEnhancementStatus status;

  /// Number of full-resolution page outputs completed in a batch.
  final int completedOutputs;

  /// Total page outputs in the active batch.
  final int totalOutputs;

  /// Whether the current preview used a supported hardware path.
  final bool usedHardwareAcceleration;

  /// Last content-free operation failure.
  final ImageEnhancementFailure? failure;

  /// Whether controls that mutate editor state must be disabled.
  bool get isBusy => status != ImageEnhancementStatus.idle;

  /// Returns a copy with explicit nullable-field clearing.
  ImageEnhancementState copyWith({
    String? pageId,
    SessionEnhancementFilter? selectedFilter,
    Uint8List? previewBytes,
    bool clearPreview = false,
    bool? isShowingOriginal,
    ImageEnhancementStatus? status,
    int? completedOutputs,
    int? totalOutputs,
    bool? usedHardwareAcceleration,
    ImageEnhancementFailure? failure,
    bool clearFailure = false,
  }) {
    return ImageEnhancementState(
      pageId: pageId ?? this.pageId,
      selectedFilter: selectedFilter ?? this.selectedFilter,
      previewBytes: clearPreview ? null : previewBytes ?? this.previewBytes,
      isShowingOriginal: isShowingOriginal ?? this.isShowingOriginal,
      status: status ?? this.status,
      completedOutputs: completedOutputs ?? this.completedOutputs,
      totalOutputs: totalOutputs ?? this.totalOutputs,
      usedHardwareAcceleration:
          usedHardwareAcceleration ?? this.usedHardwareAcceleration,
      failure: clearFailure ? null : failure ?? this.failure,
    );
  }
}
