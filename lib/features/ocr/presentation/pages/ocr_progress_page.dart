import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:patram/app/theme/radius.dart';
import 'package:patram/app/theme/spacing.dart';
import 'package:patram/core/localization/patram_localizations.dart';
import 'package:patram/core/widgets/patram_app_bar.dart';
import 'package:patram/core/widgets/patram_scaffold.dart';
import 'package:patram/core/widgets/primary_button.dart';
import 'package:patram/core/widgets/secondary_button.dart';
import 'package:patram/features/ocr/domain/entities/ocr_failure.dart';
import 'package:patram/features/ocr/presentation/pages/ocr_success_page.dart';
import 'package:patram/features/ocr/presentation/providers/ocr_provider.dart';
import 'package:patram/features/ocr/presentation/providers/ocr_state.dart';
import 'package:patram/features/ocr/presentation/widgets/ocr_progress_panel.dart';

/// Displays page-ordered OCR progress, cancellation, and targeted retry.
class OcrProgressPage extends ConsumerWidget {
  /// Creates the OCR progress screen.
  const OcrProgressPage({
    required this.onCreatePdf,
    required this.onBackToPages,
    this.onReviewText,
    this.onUpgrade,
    super.key,
  });

  /// Continues from completed OCR to PDF configuration.
  final VoidCallback onCreatePdf;

  /// Opens the required reviewable and editable text step.
  final VoidCallback? onReviewText;

  /// Returns to the session review route.
  final VoidCallback onBackToPages;

  final VoidCallback? onUpgrade;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(ocrControllerProvider);
    final controller = ref.read(ocrControllerProvider.notifier);
    final document = state.document;
    if (state.status == OcrQueueStatus.success && document != null) {
      return OcrSuccessPage(
        document: document,
        onCreatePdf: onCreatePdf,
        onBackToPages: onBackToPages,
        onReviewText: onReviewText,
      );
    }

    final body = switch (state.status) {
      OcrQueueStatus.running ||
      OcrQueueStatus.cancelling => _ProcessingBody(state: state),
      OcrQueueStatus.cancelled => _QueueStoppedBody(
        icon: Icons.stop_circle_outlined,
        title: context.patramText(
          english: 'Text recognition stopped',
          hindi: 'टेक्स्ट पहचान रुक गई',
        ),
        message: context.patramText(
          english:
              'Completed pages are still safe. You can retry only the remaining pages.',
          hindi:
              'पूरे हुए पृष्ठ सुरक्षित हैं। केवल बचे हुए पृष्ठों को फिर चलाएँ।',
        ),
        primaryLabel: context.patramText(
          english: 'Retry Remaining Pages',
          hindi: 'बचे पृष्ठ फिर चलाएँ',
        ),
        onPrimary: () => unawaited(controller.retryFailedPages()),
        onBack: onBackToPages,
      ),
      OcrQueueStatus.needsRetry => _QueueStoppedBody(
        icon: Icons.refresh_rounded,
        title: context.patramText(
          english:
              '${state.issues.length} ${state.issues.length == 1 ? 'page needs' : 'pages need'} attention',
          hindi: '${state.issues.length} पृष्ठों पर ध्यान चाहिए',
        ),
        message: context.patramText(
          english:
              'Other pages are already safe. Retry only the pages that could not be read.',
          hindi:
              'अन्य पृष्ठ सुरक्षित हैं। केवल न पढ़े जा सके पृष्ठों को फिर चलाएँ।',
        ),
        primaryLabel: context.patramText(
          english: 'Retry Failed Pages',
          hindi: 'असफल पृष्ठ फिर चलाएँ',
        ),
        onPrimary: () => unawaited(controller.retryFailedPages()),
        onBack: onBackToPages,
      ),
      OcrQueueStatus.idle
          when state.blockingFailure?.kind == OcrFailureKind.trialEnded =>
        _QueueStoppedBody(
          icon: Icons.workspace_premium_outlined,
          title: context.patramText(
            english: 'Your free OCR trial has ended.',
            hindi: 'आपका मुफ़्त OCR ट्रायल समाप्त हो गया है।',
          ),
          message: context.patramText(
            english: 'Upgrade to Patram Premium for unlimited OCR.',
            hindi: 'असीमित OCR के लिए पत्रम् प्रीमियम में अपग्रेड करें।',
          ),
          primaryLabel: context.patramText(
            english: 'Upgrade to Premium',
            hindi: 'प्रीमियम में अपग्रेड करें',
          ),
          onPrimary: onUpgrade ?? onBackToPages,
          onBack: onBackToPages,
        ),
      OcrQueueStatus.idle
          when state.blockingFailure?.kind == OcrFailureKind.pageLimitReached =>
        _QueueStoppedBody(
          icon: Icons.workspace_premium_outlined,
          title: context.patramText(
            english: 'Free OCR supports up to 25 pages per session.',
            hindi: 'मुफ़्त OCR प्रति सत्र 25 पृष्ठ तक समर्थित है।',
          ),
          message: context.patramText(
            english: 'Upgrade to Patram Premium for unlimited OCR.',
            hindi: 'असीमित OCR के लिए पत्रम् प्रीमियम में अपग्रेड करें।',
          ),
          primaryLabel: context.patramText(
            english: 'Upgrade to Premium',
            hindi: 'प्रीमियम में अपग्रेड करें',
          ),
          onPrimary: onUpgrade ?? onBackToPages,
          onBack: onBackToPages,
        ),
      OcrQueueStatus.idle => _QueueStoppedBody(
        icon: Icons.text_snippet_outlined,
        title: context.patramText(
          english: 'No pages are being read',
          hindi: 'अभी कोई पृष्ठ नहीं पढ़ा जा रहा',
        ),
        message: context.patramText(
          english:
              'Return to page review and continue when your pages are ready.',
          hindi: 'पृष्ठ समीक्षा पर लौटें और पृष्ठ तैयार होने पर जारी रखें।',
        ),
        primaryLabel: context.patramText(
          english: 'Back to Pages',
          hindi: 'पृष्ठों पर लौटें',
        ),
        onPrimary: onBackToPages,
        onBack: null,
      ),
      OcrQueueStatus.success => const SizedBox.shrink(),
    };

    return PopScope<Object?>(
      canPop: !state.isProcessing,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && state.isProcessing) {
          unawaited(controller.cancel());
        }
      },
      child: PatramScaffold(
        appBar: PatramAppBar(
          title: context.patramText(
            english: 'Recognize Text',
            hindi: 'टेक्स्ट पहचानें',
          ),
        ),
        bottomNavigationBar: state.isProcessing
            ? _CancelBar(
                isCancelling: state.status == OcrQueueStatus.cancelling,
                onCancel: () => unawaited(controller.cancel()),
              )
            : null,
        body: body,
      ),
    );
  }
}

class _ProcessingBody extends StatelessWidget {
  const _ProcessingBody({required this.state});

  final OcrState state;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxl),
        child: Column(
          children: [
            OcrProgressPanel(
              currentPageNumber: state.currentPageNumber,
              totalPages: state.totalPages,
              completedPages: state.completedPages,
              progress: state.progress,
              isCancelling: state.status == OcrQueueStatus.cancelling,
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              context.patramText(
                english:
                    'Recognition stays on this device. Images are never overwritten.',
                hindi:
                    'पहचान इसी डिवाइस पर होती है। छवियाँ कभी बदली नहीं जातीं।',
              ),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}

class _QueueStoppedBody extends StatelessWidget {
  const _QueueStoppedBody({
    required this.icon,
    required this.title,
    required this.message,
    required this.primaryLabel,
    required this.onPrimary,
    required this.onBack,
  });

  final IconData icon;
  final String title;
  final String message;
  final String primaryLabel;
  final VoidCallback onPrimary;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxl),
        child: Semantics(
          container: true,
          liveRegion: true,
          label: '$title. $message',
          child: Column(
            children: [
              ExcludeSemantics(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.secondaryContainer,
                    borderRadius: BorderRadius.circular(AppRadius.full),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Icon(icon, color: colors.onSecondaryContainer),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              Text(
                title,
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineSmall,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                message,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyLarge,
              ),
              const SizedBox(height: AppSpacing.xl),
              PrimaryButton(label: primaryLabel, onPressed: onPrimary),
              if (onBack case final back?) ...[
                const SizedBox(height: AppSpacing.sm),
                SecondaryButton(
                  label: context.patramText(
                    english: 'Back to Pages',
                    hindi: 'पृष्ठों पर लौटें',
                  ),
                  onPressed: back,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _CancelBar extends StatelessWidget {
  const _CancelBar({required this.isCancelling, required this.onCancel});

  final bool isCancelling;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.surface,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: SecondaryButton(
            label: isCancelling
                ? context.patramText(
                    english: 'Stopping…',
                    hindi: 'रोक रहे हैं…',
                  )
                : context.patramText(english: 'Cancel', hindi: 'रद्द करें'),
            semanticLabel: isCancelling
                ? context.patramText(
                    english: 'Stopping text recognition',
                    hindi: 'टेक्स्ट पहचान रोकी जा रही है',
                  )
                : context.patramText(
                    english: 'Cancel text recognition',
                    hindi: 'टेक्स्ट पहचान रद्द करें',
                  ),
            onPressed: isCancelling ? null : onCancel,
          ),
        ),
      ),
    );
  }
}
