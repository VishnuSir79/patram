import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:patram/app/theme/spacing.dart';
import 'package:patram/core/localization/patram_localizations.dart';
import 'package:patram/core/widgets/loading_view.dart';
import 'package:patram/core/widgets/patram_app_bar.dart';
import 'package:patram/core/widgets/patram_scaffold.dart';
import 'package:patram/core/widgets/primary_button.dart';
import 'package:patram/core/widgets/secondary_button.dart';
import 'package:patram/features/scanner/presentation/widgets/document_crop_editor.dart';
import 'package:patram/features/smart_id/presentation/providers/smart_id_provider.dart';
import 'package:patram/features/smart_id/presentation/providers/smart_id_state.dart';

/// Manual recrop surface backed by the scanner module's shared crop editor.
class SmartIdCropPage extends ConsumerWidget {
  /// Creates the page.
  const SmartIdCropPage({required this.onFinished, super.key});

  /// Returns to Smart ID review after apply or cancel.
  final VoidCallback onFinished;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(smartIdControllerProvider);
    final controller = ref.read(smartIdControllerProvider.notifier);
    final draft = state.recropDraft;
    if (draft == null) {
      return PatramScaffold(
        appBar: PatramAppBar(
          title: context.patramText(
            english: 'Recrop ID',
            hindi: 'आईडी फिर से क्रॉप करें',
          ),
        ),
        body: LoadingView(
          message: context.patramText(
            english: 'Preparing original image',
            hindi: 'मूल छवि तैयार हो रही है',
          ),
        ),
      );
    }
    final applying = state.phase == SmartIdPhase.loadingRecrop;
    return PopScope(
      canPop: !applying,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) {
          controller.cancelRecrop();
        }
      },
      child: PatramScaffold(
        appBar: PatramAppBar(
          title: context.patramText(
            english: 'Recrop ID',
            hindi: 'आईडी फिर से क्रॉप करें',
          ),
        ),
        constrainBody: false,
        contentPadding: const EdgeInsets.all(AppSpacing.none),
        bottomNavigationBar: Material(
          color: Theme.of(context).colorScheme.surface,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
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
                    onPressed: applying
                        ? null
                        : () {
                            controller.cancelRecrop();
                            onFinished();
                          },
                  ),
                  SecondaryButton(
                    label: context.patramText(
                      english: 'Rotate',
                      hindi: 'घुमाएँ',
                    ),
                    icon: Icons.rotate_right_rounded,
                    expand: false,
                    onPressed: applying
                        ? null
                        : controller.rotateRecropClockwise,
                  ),
                  PrimaryButton(
                    label: context.patramText(
                      english: 'Apply Crop',
                      hindi: 'क्रॉप लागू करें',
                    ),
                    icon: Icons.check_rounded,
                    expand: false,
                    isLoading: applying,
                    loadingSemanticLabel: context.patramText(
                      english: 'Applying perspective correction',
                      hindi: 'परिप्रेक्ष्य सुधार लागू हो रहा है',
                    ),
                    onPressed: () async {
                      final applied = await controller.confirmRecrop();
                      if (applied && context.mounted) {
                        onFinished();
                      }
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
        body: DocumentCropEditor(
          draft: draft,
          onCornerChanged: controller.updateRecropCorner,
        ),
      ),
    );
  }
}
