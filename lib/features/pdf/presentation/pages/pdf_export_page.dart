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
import 'package:patram/features/pdf/domain/entities/pdf_export.dart';
import 'package:patram/features/pdf/presentation/providers/pdf_export_provider.dart';
import 'package:patram/features/pdf/presentation/providers/pdf_export_state.dart';
import 'package:patram/features/pdf/presentation/widgets/pdf_export_options.dart';
import 'package:patram/features/pdf/presentation/widgets/pdf_progress_panel.dart';
import 'package:patram/features/pdf/presentation/widgets/pdf_result_panel.dart';
import 'package:patram/features/premium/presentation/providers/premium_provider.dart';

/// Configures, generates, retries, shares, and prints one approved document.
class PdfExportPage extends ConsumerWidget {
  /// Creates the PDF export screen.
  const PdfExportPage({required this.onBack, this.onUpgrade, super.key});

  /// Returns to the previous approved workflow step.
  final VoidCallback onBack;

  /// Opens the Premium upgrade flow.
  final VoidCallback? onUpgrade;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(pdfExportControllerProvider);
    final premium = ref.watch(premiumControllerProvider).entitlement.isPremium;
    final controller = ref.read(pdfExportControllerProvider.notifier);
    final body = switch (state.phase) {
      PdfExportPhase.configuring => _ConfigurationBody(
        state: state,
        premiumEnabled: premium,
        onUpgrade: onUpgrade,
        onChanged: controller.updateConfiguration,
      ),
      PdfExportPhase.generating ||
      PdfExportPhase.cancelling => _GeneratingBody(state: state),
      PdfExportPhase.cancelled => _OutcomeBody(
        icon: Icons.stop_circle_outlined,
        title: context.patramText(
          english: 'PDF generation stopped',
          hindi: 'PDF बनाना रुक गया',
        ),
        message: context.patramText(
          english:
              'Your approved pages and text are unchanged. No partial PDF was retained.',
          hindi:
              'आपके स्वीकृत पृष्ठ और टेक्स्ट नहीं बदले हैं। अधूरा PDF नहीं रखा गया।',
        ),
        primaryLabel: context.patramText(
          english: 'Retry',
          hindi: 'फिर प्रयास करें',
        ),
        onPrimary: () => unawaited(controller.retry()),
        secondaryLabel: context.patramText(
          english: 'Change Settings',
          hindi: 'सेटिंग्स बदलें',
        ),
        onSecondary: controller.discardArtifact,
      ),
      PdfExportPhase.failed => _OutcomeBody(
        icon: Icons.error_outline_rounded,
        title: context.patramText(
          english: 'PDF could not be generated',
          hindi: 'PDF नहीं बन सका',
        ),
        message: context.patramText(
          english:
              'Your document is safe. Retry the same export or adjust its settings.',
          hindi:
              'आपका दस्तावेज़ सुरक्षित है। वही निर्यात फिर चलाएँ या सेटिंग्स बदलें।',
        ),
        primaryLabel: context.patramText(
          english: 'Retry',
          hindi: 'फिर प्रयास करें',
        ),
        onPrimary: () => unawaited(controller.retry()),
        secondaryLabel: context.patramText(
          english: 'Change Settings',
          hindi: 'सेटिंग्स बदलें',
        ),
        onSecondary: controller.discardArtifact,
      ),
      PdfExportPhase.ready when state.artifact != null => _ReadyBody(
        state: state,
        onShare: () => unawaited(controller.share()),
        onPrint: () => unawaited(controller.print()),
      ),
      PdfExportPhase.ready => _OutcomeBody(
        icon: Icons.error_outline_rounded,
        title: context.patramText(
          english: 'PDF preview is unavailable',
          hindi: 'PDF पूर्वावलोकन उपलब्ध नहीं है',
        ),
        message: context.patramText(
          english:
              'Your approved pages are safe. Generate the PDF again to restore the preview.',
          hindi:
              'आपके स्वीकृत पृष्ठ सुरक्षित हैं। पूर्वावलोकन वापस पाने के लिए PDF फिर से बनाएँ।',
        ),
        primaryLabel: context.patramText(
          english: 'Generate Again',
          hindi: 'फिर से बनाएँ',
        ),
        onPrimary: () {
          controller.discardArtifact();
          unawaited(controller.generate());
        },
        secondaryLabel: context.patramText(english: 'Back', hindi: 'वापस'),
        onSecondary: onBack,
      ),
      PdfExportPhase.handingOff => const _HandoffBody(),
      PdfExportPhase.handedOff => _OutcomeBody(
        icon: state.handoffKind == PdfHandoffKind.print
            ? Icons.print_outlined
            : Icons.share_outlined,
        title: state.handoffKind == PdfHandoffKind.print
            ? context.patramText(
                english: 'Sent to Android printing',
                hindi: 'Android प्रिंटिंग को भेजा गया',
              )
            : context.patramText(
                english: 'Sent to Android sharing',
                hindi: 'Android शेयरिंग को भेजा गया',
              ),
        message: context.patramText(
          english:
              'Patram completed its local handoff. The destination’s transfer or retention status is not verified.',
          hindi:
              'Patram ने स्थानीय हस्तांतरण पूरा किया। गंतव्य पर भेजने या रखने की स्थिति सत्यापित नहीं है।',
        ),
        primaryLabel: context.patramText(
          english: 'Generate Again',
          hindi: 'फिर बनाएँ',
        ),
        onPrimary: controller.discardArtifact,
        secondaryLabel: context.patramText(english: 'Back', hindi: 'वापस'),
        onSecondary: onBack,
      ),
    };

    return PopScope<Object?>(
      canPop: !state.isBusy,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && state.phase == PdfExportPhase.generating) {
          unawaited(controller.cancel());
        } else if (didPop) {
          controller.discardArtifact();
        }
      },
      child: PatramScaffold(
        appBar: PatramAppBar(
          title: context.patramText(
            english: 'Export PDF',
            hindi: 'PDF निर्यात करें',
          ),
          leading: IconButton(
            tooltip: context.patramText(english: 'Back', hindi: 'वापस'),
            onPressed: state.isBusy
                ? state.phase == PdfExportPhase.generating
                      ? () => unawaited(controller.cancel())
                      : null
                : () {
                    controller.discardArtifact();
                    onBack();
                  },
            icon: const Icon(Icons.arrow_back_rounded),
          ),
        ),
        bottomNavigationBar: _bottomBar(context, state, controller),
        body: body,
      ),
    );
  }

  Widget? _bottomBar(
    BuildContext context,
    PdfExportState state,
    PdfExportController controller,
  ) {
    return switch (state.phase) {
      PdfExportPhase.configuring => _ActionBar(
        child: PrimaryButton(
          label: context.patramText(
            english: 'Generate PDF',
            hindi: 'PDF बनाएँ',
          ),
          icon: Icons.picture_as_pdf_outlined,
          onPressed: state.totalPages == 0
              ? null
              : () => unawaited(controller.generate()),
        ),
      ),
      PdfExportPhase.generating || PdfExportPhase.cancelling => _ActionBar(
        child: SecondaryButton(
          label: state.phase == PdfExportPhase.cancelling
              ? context.patramText(english: 'Stopping…', hindi: 'रोक रहे हैं…')
              : context.patramText(english: 'Cancel', hindi: 'रद्द करें'),
          onPressed: state.phase == PdfExportPhase.cancelling
              ? null
              : () => unawaited(controller.cancel()),
        ),
      ),
      _ => null,
    };
  }
}

class _ConfigurationBody extends StatelessWidget {
  const _ConfigurationBody({
    required this.state,
    required this.premiumEnabled,
    required this.onChanged,
    this.onUpgrade,
  });

  final PdfExportState state;
  final bool premiumEnabled;
  final ValueChanged<PdfExportConfiguration> onChanged;
  final VoidCallback? onUpgrade;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
      child: state.configurationLocked
          ? _LockedConfigurationSummary(configuration: state.configuration)
          : PdfExportOptions(
              configuration: state.configuration,
              searchableAvailable: state.searchableAvailable,
              premiumEnabled: premiumEnabled,
              onChanged: onChanged,
              onUpgrade: onUpgrade,
            ),
    );
  }
}

class _LockedConfigurationSummary extends StatelessWidget {
  const _LockedConfigurationSummary({required this.configuration});

  final PdfExportConfiguration configuration;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.panel),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          children: [
            Icon(Icons.auto_awesome_mosaic_outlined, color: colors.primary),
            const SizedBox(height: AppSpacing.sm),
            Text(
              context.patramText(
                english: 'Approved A4 layout',
                hindi: 'स्वीकृत A4 लेआउट',
              ),
              style: Theme.of(context).textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              context.patramText(
                english:
                    'Smart ID already composed the page, margins, and side alignment. PDF export will preserve that approved layout.',
                hindi:
                    'Smart ID ने पृष्ठ, मार्जिन और दोनों ओर का संरेखण तैयार कर दिया है। PDF निर्यात इसी स्वीकृत लेआउट को रखेगा।',
              ),
              style: Theme.of(context).textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _GeneratingBody extends StatelessWidget {
  const _GeneratingBody({required this.state});

  final PdfExportState state;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxl),
        child: Column(
          children: [
            PdfProgressPanel(
              currentPageNumber: state.currentPageNumber,
              completedPages: state.completedPages,
              totalPages: state.totalPages,
              progress: state.progress,
              isCancelling: state.phase == PdfExportPhase.cancelling,
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              context.patramText(
                english:
                    'Generation stays on this device and never changes your source pages.',
                hindi:
                    'PDF इसी डिवाइस पर बनता है और आपके मूल पृष्ठ नहीं बदलता।',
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

class _ReadyBody extends StatelessWidget {
  const _ReadyBody({
    required this.state,
    required this.onShare,
    required this.onPrint,
  });

  final PdfExportState state;
  final VoidCallback onShare;
  final VoidCallback onPrint;

  @override
  Widget build(BuildContext context) {
    final artifact = state.artifact!;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxl),
        child: Column(
          children: [
            PdfResultPanel(artifact: artifact),
            if (state.failure != null) ...[
              const SizedBox(height: AppSpacing.md),
              Semantics(
                liveRegion: true,
                child: Text(
                  context.patramText(
                    english:
                        'Android could not open that destination. The PDF is still ready.',
                    hindi:
                        'Android वह गंतव्य नहीं खोल सका। PDF अभी भी तैयार है।',
                  ),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.error,
                  ),
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.xl),
            PrimaryButton(
              label: context.patramText(
                english: 'Share PDF',
                hindi: 'PDF साझा करें',
              ),
              icon: Icons.share_outlined,
              onPressed: onShare,
            ),
            const SizedBox(height: AppSpacing.sm),
            SecondaryButton(
              label: context.patramText(
                english: 'Print PDF',
                hindi: 'PDF प्रिंट करें',
              ),
              icon: Icons.print_outlined,
              onPressed: onPrint,
            ),
          ],
        ),
      ),
    );
  }
}

class _HandoffBody extends StatelessWidget {
  const _HandoffBody();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Semantics(
        liveRegion: true,
        label: context.patramText(
          english: 'Opening Android destination',
          hindi: 'Android गंतव्य खोला जा रहा है',
        ),
        child: ExcludeSemantics(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: AppSpacing.lg),
              Text(
                context.patramText(
                  english: 'Opening Android destination…',
                  hindi: 'Android गंतव्य खोला जा रहा है…',
                ),
                style: Theme.of(context).textTheme.bodyLarge,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OutcomeBody extends StatelessWidget {
  const _OutcomeBody({
    required this.icon,
    required this.title,
    required this.message,
    required this.primaryLabel,
    required this.onPrimary,
    required this.secondaryLabel,
    required this.onSecondary,
  });

  final IconData icon;
  final String title;
  final String message;
  final String primaryLabel;
  final VoidCallback onPrimary;
  final String secondaryLabel;
  final VoidCallback onSecondary;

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
              const SizedBox(height: AppSpacing.sm),
              SecondaryButton(label: secondaryLabel, onPressed: onSecondary),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionBar extends StatelessWidget {
  const _ActionBar({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.surface,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppSpacing.maxContentWidth,
              ),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
