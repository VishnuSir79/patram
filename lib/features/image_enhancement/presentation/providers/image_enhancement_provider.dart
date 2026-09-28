import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:patram/features/document_session/domain/entities/scan_session.dart';
import 'package:patram/features/document_session/domain/entities/session_image.dart';
import 'package:patram/features/document_session/domain/entities/session_page.dart';
import 'package:patram/features/document_session/presentation/providers/document_session_provider.dart';
import 'package:patram/features/image_enhancement/data/datasources/opencv_image_enhancement_engine.dart';
import 'package:patram/features/image_enhancement/data/repositories/image_enhancement_repository_impl.dart';
import 'package:patram/features/image_enhancement/domain/entities/image_enhancement_failure.dart';
import 'package:patram/features/image_enhancement/domain/repositories/image_enhancement_repository.dart';
import 'package:patram/features/image_enhancement/domain/usecases/apply_image_enhancement.dart';
import 'package:patram/features/image_enhancement/domain/usecases/build_enhancement_parameters.dart';
import 'package:patram/features/image_enhancement/domain/usecases/render_enhancement_preview.dart';
import 'package:patram/features/image_enhancement/presentation/providers/image_enhancement_state.dart';

/// Enhancement repository binding, replaceable by deterministic test doubles.
final imageEnhancementRepositoryProvider = Provider<ImageEnhancementRepository>(
  (ref) {
    final repository = ImageEnhancementRepositoryImpl(
      const OpenCvImageEnhancementEngine(),
    );
    ref.onDispose(repository.clearPreviewCache);
    return repository;
  },
);

/// Active-page enhancement editor.
final imageEnhancementControllerProvider =
    NotifierProvider<ImageEnhancementController, ImageEnhancementState>(
      ImageEnhancementController.new,
    );

/// Coordinates recipes, rendering, batching, and atomic session commits.
final class ImageEnhancementController extends Notifier<ImageEnhancementState> {
  static const previewMaximumDimension = 1280;

  late ImageEnhancementRepository _repository;
  late BuildEnhancementParameters _buildParameters;
  late RenderEnhancementPreview _renderPreview;
  late ApplyImageEnhancement _applyEnhancement;
  var _requestGeneration = 0;

  @override
  ImageEnhancementState build() {
    _requestGeneration += 1;
    _repository = ref.watch(imageEnhancementRepositoryProvider);
    _buildParameters = const BuildEnhancementParameters();
    _renderPreview = RenderEnhancementPreview(_repository);
    _applyEnhancement = ApplyImageEnhancement(_repository);
    final page = ref.watch(
      documentSessionControllerProvider.select(
        (value) => value.session?.currentPage,
      ),
    );
    return ImageEnhancementState.initial(
      pageId: page?.pageId,
      selectedFilter:
          page?.enhancementMetadata.filter ?? SessionEnhancementFilter.original,
    );
  }

  /// Selects a filter and renders a bounded live preview of the active page.
  Future<void> selectFilter(SessionEnhancementFilter filter) async {
    if (state.isBusy) {
      return;
    }
    final page = _currentPage();
    final generation = ++_requestGeneration;
    if (filter == SessionEnhancementFilter.original) {
      state = state.copyWith(
        selectedFilter: filter,
        clearPreview: true,
        clearFailure: true,
        usedHardwareAcceleration: false,
      );
      return;
    }
    final parameters = _buildParameters(filter);
    state = state.copyWith(
      selectedFilter: filter,
      clearPreview: true,
      status: ImageEnhancementStatus.renderingPreview,
      isShowingOriginal: false,
      clearFailure: true,
    );
    try {
      final preview = await _renderPreview(
        source: page.enhancementSourceImage,
        filter: filter,
        parameters: parameters,
        maximumDimension: previewMaximumDimension,
      );
      if (!_isCurrentRequest(generation, page.pageId, filter)) {
        return;
      }
      state = state.copyWith(
        previewBytes: preview.bytes,
        status: ImageEnhancementStatus.idle,
        usedHardwareAcceleration: preview.usedHardwareAcceleration,
      );
    } on ImageEnhancementFailure catch (failure) {
      _finishWithFailure(generation, page.pageId, failure);
    } on Object {
      _finishWithFailure(
        generation,
        page.pageId,
        const ImageEnhancementFailure(
          kind: ImageEnhancementFailureKind.processingFailed,
          code: 'image_enhancement_preview_failed',
        ),
      );
    }
  }

  /// Displays the pre-enhancement input for the duration of a hold gesture.
  void setShowingOriginal(bool value) {
    if (state.pageId == null || state.isShowingOriginal == value) {
      return;
    }
    state = state.copyWith(isShowingOriginal: value);
  }

  /// Resets the editor to the unenhanced post-crop input.
  void reset() {
    if (state.isBusy) {
      return;
    }
    _requestGeneration += 1;
    state = state.copyWith(
      selectedFilter: SessionEnhancementFilter.original,
      clearPreview: true,
      isShowingOriginal: false,
      usedHardwareAcceleration: false,
      clearFailure: true,
    );
  }

  /// Applies the selected treatment to the active page as one undoable action.
  Future<bool> applyCurrentPage() async {
    if (state.isBusy) {
      return false;
    }
    final page = _currentPage();
    final filter = state.selectedFilter;
    final parameters = _buildParameters(filter);
    final generation = ++_requestGeneration;
    state = state.copyWith(
      status: ImageEnhancementStatus.applyingCurrent,
      completedOutputs: 0,
      totalOutputs: 1,
      isShowingOriginal: false,
      clearFailure: true,
    );
    SessionEnhancementMetadata? metadata;
    try {
      metadata = await _applyEnhancement(
        page: page,
        filter: filter,
        parameters: parameters,
      );
      if (!_pageSourceIsCurrent(page)) {
        await _discardMetadata(metadata);
        return false;
      }
      await ref
          .read(documentSessionControllerProvider.notifier)
          .applyEnhancements({page.pageId: metadata});
      await _commitMetadata(metadata);
      if (generation == _requestGeneration) {
        state = state.copyWith(
          status: ImageEnhancementStatus.idle,
          completedOutputs: 1,
          clearPreview: true,
        );
      }
      return true;
    } on ImageEnhancementFailure catch (failure) {
      await _discardMetadata(metadata);
      _finishWithFailure(generation, page.pageId, failure);
      return false;
    } on Object {
      await _discardMetadata(metadata);
      _finishWithFailure(
        generation,
        page.pageId,
        const ImageEnhancementFailure(
          kind: ImageEnhancementFailureKind.processingFailed,
          code: 'image_enhancement_apply_failed',
        ),
      );
      return false;
    }
  }

  /// Applies one treatment sequentially, then commits all pages atomically.
  Future<bool> applyToAllPages() async {
    if (state.isBusy) {
      return false;
    }
    final session = _currentSession();
    final pages = List<SessionPage>.unmodifiable(session.pages);
    final filter = state.selectedFilter;
    final parameters = _buildParameters(filter);
    final generation = ++_requestGeneration;
    final outputs = <String, SessionEnhancementMetadata>{};
    state = state.copyWith(
      status: ImageEnhancementStatus.applyingAll,
      completedOutputs: 0,
      totalOutputs: pages.length,
      isShowingOriginal: false,
      clearFailure: true,
    );
    try {
      for (var index = 0; index < pages.length; index += 1) {
        final page = pages[index];
        outputs[page.pageId] = await _applyEnhancement(
          page: page,
          filter: filter,
          parameters: parameters,
        );
        if (generation != _requestGeneration) {
          await _discardAll(outputs.values);
          return false;
        }
        state = state.copyWith(completedOutputs: index + 1);
      }
      if (!_sessionSourcesAreCurrent(session, pages)) {
        await _discardAll(outputs.values);
        return false;
      }
      await ref
          .read(documentSessionControllerProvider.notifier)
          .applyEnhancements(outputs);
      await _commitAll(outputs.values);
      if (generation == _requestGeneration) {
        state = state.copyWith(
          status: ImageEnhancementStatus.idle,
          clearPreview: true,
        );
      }
      return true;
    } on ImageEnhancementFailure catch (failure) {
      await _discardAll(outputs.values);
      _finishWithFailure(generation, state.pageId, failure);
      return false;
    } on Object {
      await _discardAll(outputs.values);
      _finishWithFailure(
        generation,
        state.pageId,
        const ImageEnhancementFailure(
          kind: ImageEnhancementFailureKind.processingFailed,
          code: 'image_enhancement_batch_failed',
        ),
      );
      return false;
    }
  }

  /// Clears the last recoverable editor failure.
  void clearFailure() {
    state = state.copyWith(clearFailure: true);
  }

  SessionPage _currentPage() {
    final page = _currentSession().currentPage;
    if (page == null) {
      throw const ImageEnhancementFailure(
        kind: ImageEnhancementFailureKind.invalidSource,
        code: 'image_enhancement_page_not_found',
      );
    }
    return page;
  }

  ScanSession _currentSession() {
    final session = ref.read(documentSessionControllerProvider).session;
    if (session == null || session.pages.isEmpty) {
      throw const ImageEnhancementFailure(
        kind: ImageEnhancementFailureKind.invalidSource,
        code: 'image_enhancement_session_not_found',
      );
    }
    return session;
  }

  bool _isCurrentRequest(
    int generation,
    String pageId,
    SessionEnhancementFilter filter,
  ) {
    return generation == _requestGeneration &&
        state.pageId == pageId &&
        state.selectedFilter == filter;
  }

  bool _pageSourceIsCurrent(SessionPage expected) {
    final session = ref.read(documentSessionControllerProvider).session;
    if (session == null) {
      return false;
    }
    final matches = session.pages.where(
      (page) => page.pageId == expected.pageId,
    );
    return matches.length == 1 &&
        matches.single.enhancementSourceImage ==
            expected.enhancementSourceImage;
  }

  bool _sessionSourcesAreCurrent(
    ScanSession expectedSession,
    List<SessionPage> expectedPages,
  ) {
    final current = ref.read(documentSessionControllerProvider).session;
    if (current == null ||
        current.sessionId != expectedSession.sessionId ||
        current.pages.length != expectedPages.length) {
      return false;
    }
    final currentById = {for (final page in current.pages) page.pageId: page};
    return expectedPages.every((page) {
      return currentById[page.pageId]?.enhancementSourceImage ==
          page.enhancementSourceImage;
    });
  }

  void _finishWithFailure(
    int generation,
    String? pageId,
    ImageEnhancementFailure failure,
  ) {
    if (generation != _requestGeneration || state.pageId != pageId) {
      return;
    }
    state = state.copyWith(
      status: ImageEnhancementStatus.idle,
      clearPreview: true,
      isShowingOriginal: false,
      failure: failure,
    );
  }

  Future<void> _discardMetadata(SessionEnhancementMetadata? metadata) async {
    final output = metadata?.outputImage;
    if (output == null) {
      return;
    }
    try {
      await _repository.discardOutput(output);
    } on Object {
      return;
    }
  }

  Future<void> _commitMetadata(SessionEnhancementMetadata metadata) async {
    final output = metadata.outputImage;
    if (output == null) {
      return;
    }
    try {
      await _repository.commitOutput(output);
    } on Object {
      return;
    }
  }

  Future<void> _commitAll(Iterable<SessionEnhancementMetadata> metadata) async {
    for (final item in metadata) {
      await _commitMetadata(item);
    }
  }

  Future<void> _discardAll(
    Iterable<SessionEnhancementMetadata> metadata,
  ) async {
    for (final item in metadata) {
      await _discardMetadata(item);
    }
  }
}
