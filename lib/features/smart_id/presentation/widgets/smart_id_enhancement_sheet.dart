import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:patram/app/theme/radius.dart';
import 'package:patram/app/theme/spacing.dart';
import 'package:patram/core/localization/patram_localizations.dart';
import 'package:patram/core/widgets/primary_button.dart';
import 'package:patram/core/widgets/secondary_button.dart';
import 'package:patram/features/document_session/domain/repositories/session_image_repository.dart';
import 'package:patram/features/document_session/presentation/widgets/session_image_view.dart';
import 'package:patram/features/image_enhancement/presentation/widgets/enhancement_filter_selector.dart';
import 'package:patram/features/smart_id/presentation/providers/smart_id_provider.dart';
import 'package:patram/features/smart_id/presentation/providers/smart_id_state.dart';

/// Smart ID enhancement surface reusing the existing filter engine and selector.
class SmartIdEnhancementSheet extends ConsumerWidget {
  /// Creates the sheet.
  const SmartIdEnhancementSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(smartIdControllerProvider);
    final controller = ref.read(smartIdControllerProvider.notifier);
    final capture = state.selectedCapture;
    if (capture == null) {
      return const SizedBox.shrink();
    }
    final preview = state.enhancementPreviewBytes;
    final isApplying = state.phase == SmartIdPhase.applyingEnhancement;
    return SafeArea(
      child: Column(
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
                      english: 'Enhance ID side',
                      hindi: 'आईडी के भाग को बेहतर बनाएँ',
                    ),
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  tooltip: context.patramText(
                    english: 'Close enhancement editor',
                    hindi: 'एन्हांसमेंट संपादक बंद करें',
                  ),
                  onPressed: isApplying
                      ? null
                      : () {
                          controller.closeEnhancement();
                          Navigator.of(context).pop();
                        },
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(AppRadius.panel),
                  border: Border.all(
                    color: Theme.of(context).colorScheme.outlineVariant,
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.panel),
                  child: preview == null
                      ? SessionImageView(
                          image: capture.page.currentPreviewImage,
                          variant: SessionImageVariant.preview,
                          quarterTurns:
                              capture.page.rotationMetadata.quarterTurns,
                          semanticLabel: context.patramText(
                            english: 'Selected ID side enhancement preview',
                            hindi:
                                'चुने हुए आईडी भाग के एन्हांसमेंट का पूर्वावलोकन',
                          ),
                        )
                      : RotatedBox(
                          quarterTurns:
                              capture.page.rotationMetadata.quarterTurns,
                          child: Semantics(
                            image: true,
                            label: context.patramText(
                              english: 'Selected filter preview',
                              hindi: 'चुने हुए फ़िल्टर का पूर्वावलोकन',
                            ),
                            child: Image.memory(
                              preview,
                              fit: BoxFit.contain,
                              gaplessPlayback: true,
                              excludeFromSemantics: true,
                            ),
                          ),
                        ),
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          EnhancementFilterSelector(
            selectedFilter: state.enhancementFilter,
            enabled: !isApplying,
            onSelected: controller.previewFilter,
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Wrap(
              alignment: WrapAlignment.end,
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                SecondaryButton(
                  label: context.patramText(
                    english: 'Cancel',
                    hindi: 'रद्द करें',
                  ),
                  expand: false,
                  onPressed: isApplying
                      ? null
                      : () {
                          controller.closeEnhancement();
                          Navigator.of(context).pop();
                        },
                ),
                PrimaryButton(
                  label: context.patramText(
                    english: 'Apply',
                    hindi: 'लागू करें',
                  ),
                  icon: Icons.check_rounded,
                  expand: false,
                  isLoading: isApplying,
                  loadingSemanticLabel: context.patramText(
                    english: 'Applying ID enhancement',
                    hindi: 'आईडी एन्हांसमेंट लागू हो रहा है',
                  ),
                  onPressed: () async {
                    final applied = await controller.applyEnhancement();
                    if (context.mounted && applied) {
                      Navigator.of(context).pop();
                    }
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
