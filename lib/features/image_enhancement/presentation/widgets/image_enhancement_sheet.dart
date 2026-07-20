import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:patram/app/theme/spacing.dart';
import 'package:patram/core/widgets/primary_button.dart';
import 'package:patram/core/widgets/secondary_button.dart';
import 'package:patram/features/document_session/presentation/providers/document_session_provider.dart';
import 'package:patram/features/image_enhancement/domain/entities/image_enhancement_failure.dart';
import 'package:patram/features/image_enhancement/presentation/providers/image_enhancement_provider.dart';
import 'package:patram/features/image_enhancement/presentation/providers/image_enhancement_state.dart';
import 'package:patram/features/image_enhancement/presentation/widgets/enhancement_filter_selector.dart';
import 'package:patram/features/image_enhancement/presentation/widgets/enhancement_preview_surface.dart';

/// Modal enhancement workspace that leaves the page session route unchanged.
class ImageEnhancementSheet extends ConsumerWidget {
  /// Creates the workspace.
  const ImageEnhancementSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(documentSessionControllerProvider).session;
    final page = session?.currentPage;
    final state = ref.watch(imageEnhancementControllerProvider);
    final controller = ref.read(imageEnhancementControllerProvider.notifier);
    if (session == null || page == null) {
      return const SizedBox.shrink();
    }
    final pageNumber = session.currentPageIndex + 1;
    final previewHeight = MediaQuery.sizeOf(context).height * 0.42;

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.only(bottom: AppSpacing.xl),
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              AppSpacing.lg,
              AppSpacing.xs,
              AppSpacing.xs,
              AppSpacing.sm,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Enhance page $pageNumber',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  tooltip: 'Close enhancement editor',
                  onPressed: state.isBusy
                      ? null
                      : () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: SizedBox(
              height: previewHeight,
              child: EnhancementPreviewSurface(
                page: page,
                pageNumber: pageNumber,
                state: state,
                onShowOriginalChanged: controller.setShowingOriginal,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          EnhancementFilterSelector(
            selectedFilter: state.selectedFilter,
            enabled: !state.isBusy,
            onSelected: controller.selectFilter,
          ),
          const SizedBox(height: AppSpacing.md),
          if (state.failure case final failure?)
            _EnhancementFailureNotice(
              failure: failure,
              onDismiss: controller.clearFailure,
            ),
          if (state.status == ImageEnhancementStatus.applyingAll)
            _BatchProgress(
              completed: state.completedOutputs,
              total: state.totalOutputs,
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: Wrap(
              alignment: WrapAlignment.end,
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                SecondaryButton(
                  label: state.isShowingOriginal
                      ? 'Show enhanced'
                      : 'Show original',
                  semanticLabel: state.isShowingOriginal
                      ? 'Show enhanced preview'
                      : 'Show image before enhancement',
                  icon: Icons.compare_rounded,
                  expand: false,
                  onPressed: state.isBusy
                      ? null
                      : () => controller.setShowingOriginal(
                          !state.isShowingOriginal,
                        ),
                ),
                SecondaryButton(
                  label: 'Reset',
                  icon: Icons.restart_alt_rounded,
                  expand: false,
                  onPressed: state.isBusy ? null : controller.reset,
                ),
                if (session.pages.length > 1)
                  SecondaryButton(
                    label: 'Apply to all ${session.pages.length} pages',
                    semanticLabel:
                        'Apply selected filter to all ${session.pages.length} pages',
                    icon: Icons.layers_rounded,
                    expand: false,
                    onPressed: state.isBusy
                        ? null
                        : () => _applyAll(context, controller),
                  ),
                PrimaryButton(
                  label: 'Apply to page',
                  semanticLabel: 'Apply selected filter to current page',
                  icon: Icons.check_rounded,
                  expand: false,
                  isLoading:
                      state.status == ImageEnhancementStatus.applyingCurrent,
                  loadingSemanticLabel: 'Applying filter to current page',
                  onPressed: state.isBusy
                      ? null
                      : () => _applyCurrent(context, controller),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _applyCurrent(
    BuildContext context,
    ImageEnhancementController controller,
  ) async {
    final applied = await controller.applyCurrentPage();
    if (!context.mounted || !applied) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Filter applied to this page.')),
    );
  }

  Future<void> _applyAll(
    BuildContext context,
    ImageEnhancementController controller,
  ) async {
    final applied = await controller.applyToAllPages();
    if (!context.mounted || !applied) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Filter applied to all pages.')),
    );
  }
}

class _BatchProgress extends StatelessWidget {
  const _BatchProgress({required this.completed, required this.total});

  final int completed;
  final int total;

  @override
  Widget build(BuildContext context) {
    final progress = total == 0 ? null : completed / total;
    return Semantics(
      liveRegion: true,
      label: 'Enhancing page ${completed + 1} of $total',
      value: '$completed of $total complete',
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.none,
          AppSpacing.lg,
          AppSpacing.md,
        ),
        child: LinearProgressIndicator(value: progress),
      ),
    );
  }
}

class _EnhancementFailureNotice extends StatelessWidget {
  const _EnhancementFailureNotice({
    required this.failure,
    required this.onDismiss,
  });

  final ImageEnhancementFailure failure;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final message = switch (failure.kind) {
      ImageEnhancementFailureKind.invalidSource ||
      ImageEnhancementFailureKind.sourceUnavailable =>
        'The source image is no longer available.',
      _ => 'Patram could not apply that image treatment.',
    };
    return Semantics(
      liveRegion: true,
      child: Material(
        color: Theme.of(context).colorScheme.errorContainer,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            AppSpacing.lg,
            AppSpacing.xs,
            AppSpacing.xs,
            AppSpacing.xs,
          ),
          child: Row(
            children: [
              Expanded(child: Text(message)),
              IconButton(
                tooltip: 'Dismiss enhancement error',
                onPressed: onDismiss,
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
