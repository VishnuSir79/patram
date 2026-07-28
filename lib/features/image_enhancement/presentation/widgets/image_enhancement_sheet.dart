import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:patram/app/theme/spacing.dart';
import 'package:patram/core/localization/patram_localizations.dart';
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
                    context.patramText(
                      english: 'Enhance page $pageNumber',
                      hindi: 'पृष्ठ $pageNumber सुधारें',
                    ),
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  tooltip: context.patramText(
                    english: 'Close enhancement editor',
                    hindi: 'सुधार संपादक बंद करें',
                  ),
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
                      ? context.patramText(
                          english: 'Show enhanced',
                          hindi: 'सुधरी छवि दिखाएँ',
                        )
                      : context.patramText(
                          english: 'Show original',
                          hindi: 'मूल दिखाएँ',
                        ),
                  semanticLabel: state.isShowingOriginal
                      ? context.patramText(
                          english: 'Show enhanced preview',
                          hindi: 'सुधरा पूर्वावलोकन दिखाएँ',
                        )
                      : context.patramText(
                          english: 'Show image before enhancement',
                          hindi: 'सुधार से पहले की छवि दिखाएँ',
                        ),
                  icon: Icons.compare_rounded,
                  expand: false,
                  onPressed: state.isBusy
                      ? null
                      : () => controller.setShowingOriginal(
                          !state.isShowingOriginal,
                        ),
                ),
                SecondaryButton(
                  label: context.patramText(
                    english: 'Reset',
                    hindi: 'रीसेट करें',
                  ),
                  icon: Icons.restart_alt_rounded,
                  expand: false,
                  onPressed: state.isBusy ? null : controller.reset,
                ),
                if (session.pages.length > 1)
                  SecondaryButton(
                    label: context.patramText(
                      english: 'Apply to all ${session.pages.length} pages',
                      hindi: 'सभी ${session.pages.length} पृष्ठों पर लागू करें',
                    ),
                    semanticLabel: context.patramText(
                      english:
                          'Apply selected filter to all ${session.pages.length} pages',
                      hindi:
                          'चुना फ़िल्टर सभी ${session.pages.length} पृष्ठों पर लागू करें',
                    ),
                    icon: Icons.layers_rounded,
                    expand: false,
                    onPressed: state.isBusy
                        ? null
                        : () => _applyAll(context, controller),
                  ),
                PrimaryButton(
                  label: context.patramText(
                    english: 'Apply to page',
                    hindi: 'पृष्ठ पर लागू करें',
                  ),
                  semanticLabel: context.patramText(
                    english: 'Apply selected filter to current page',
                    hindi: 'चुना फ़िल्टर वर्तमान पृष्ठ पर लागू करें',
                  ),
                  icon: Icons.check_rounded,
                  expand: false,
                  isLoading:
                      state.status == ImageEnhancementStatus.applyingCurrent,
                  loadingSemanticLabel: context.patramText(
                    english: 'Applying filter to current page',
                    hindi: 'फ़िल्टर वर्तमान पृष्ठ पर लागू हो रहा है',
                  ),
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
      SnackBar(
        content: Text(
          context.patramText(
            english: 'Filter applied to this page.',
            hindi: 'फ़िल्टर इस पृष्ठ पर लागू हो गया।',
          ),
        ),
      ),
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
      SnackBar(
        content: Text(
          context.patramText(
            english: 'Filter applied to all pages.',
            hindi: 'फ़िल्टर सभी पृष्ठों पर लागू हो गया।',
          ),
        ),
      ),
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
      label: context.patramText(
        english: 'Enhancing page ${completed + 1} of $total',
        hindi: 'पृष्ठ ${completed + 1}, कुल $total सुधारा जा रहा है',
      ),
      value: context.patramText(
        english: '$completed of $total complete',
        hindi: '$total में से $completed पूरे',
      ),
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
      ImageEnhancementFailureKind.sourceUnavailable => context.patramText(
        english: 'The source image is no longer available.',
        hindi: 'मूल छवि अब उपलब्ध नहीं है।',
      ),
      _ => context.patramText(
        english: 'Patram could not apply that image treatment.',
        hindi: 'Patram यह छवि सुधार लागू नहीं कर सका।',
      ),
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
                tooltip: context.patramText(
                  english: 'Dismiss enhancement error',
                  hindi: 'सुधार त्रुटि हटाएँ',
                ),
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
