import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:patram/app/theme/spacing.dart';
import 'package:patram/core/localization/patram_localizations.dart';
import 'package:patram/core/widgets/patram_app_bar.dart';
import 'package:patram/core/widgets/patram_scaffold.dart';
import 'package:patram/core/widgets/primary_button.dart';
import 'package:patram/core/widgets/secondary_button.dart';
import 'package:patram/features/pdf/presentation/providers/pdf_merge_provider.dart';

final class PdfMergePage extends ConsumerWidget {
  const PdfMergePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(pdfMergeControllerProvider);
    final controller = ref.read(pdfMergeControllerProvider.notifier);
    final busy =
        state.phase == PdfMergePhase.merging ||
        state.phase == PdfMergePhase.sharing;
    return PatramScaffold(
      appBar: PatramAppBar(
        title: context.patramText(english: 'Merge PDFs', hindi: 'PDF जोड़ें'),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
          child: Column(
            children: [
              Icon(
                Icons.call_merge_rounded,
                size: AppSpacing.hero,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                context.patramText(
                  english: state.sources.isEmpty
                      ? 'Choose two or more PDFs'
                      : '${state.sources.length} PDFs selected',
                  hindi: state.sources.isEmpty
                      ? 'दो या अधिक PDF चुनें'
                      : '${state.sources.length} PDF चुने गए',
                ),
                style: Theme.of(context).textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                context.patramText(
                  english:
                      'Files are merged in the order returned by Android. Source PDFs are never modified.',
                  hindi:
                      'फ़ाइलें Android द्वारा दिए गए क्रम में जोड़ी जाती हैं। मूल PDF कभी नहीं बदली जातीं।',
                ),
                textAlign: TextAlign.center,
              ),
              if (state.failureCode != null) ...[
                const SizedBox(height: AppSpacing.md),
                Text(
                  _failureMessage(context, state.failureCode!),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                  textAlign: TextAlign.center,
                ),
              ],
              if (busy) ...[
                const SizedBox(height: AppSpacing.xl),
                const CircularProgressIndicator(),
              ],
              const SizedBox(height: AppSpacing.xl),
              SecondaryButton(
                label: context.patramText(
                  english: 'Choose PDFs',
                  hindi: 'PDF चुनें',
                ),
                icon: Icons.folder_open_outlined,
                onPressed: busy ? null : () => unawaited(controller.select()),
              ),
              const SizedBox(height: AppSpacing.sm),
              if (state.output == null)
                PrimaryButton(
                  label: context.patramText(
                    english: 'Merge PDFs',
                    hindi: 'PDF जोड़ें',
                  ),
                  icon: Icons.call_merge_rounded,
                  onPressed: busy || state.sources.length < 2
                      ? null
                      : () => unawaited(controller.merge()),
                )
              else
                PrimaryButton(
                  label: context.patramText(
                    english: 'Share Merged PDF',
                    hindi: 'जुड़ी हुई PDF साझा करें',
                  ),
                  icon: Icons.share_outlined,
                  onPressed: busy ? null : () => unawaited(controller.share()),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

String _failureMessage(BuildContext context, String code) {
  if (code == 'premium_pdf_merge_required') {
    return context.patramText(
      english: 'PDF Merge requires an active Patram Premium subscription.',
      hindi: 'PDF जोड़ने के लिए सक्रिय पत्रम् प्रीमियम सदस्यता आवश्यक है।',
    );
  }
  if (code == 'pdf_merge_two_required') {
    return context.patramText(
      english: 'Choose at least two PDF files.',
      hindi: 'कम से कम दो PDF फ़ाइलें चुनें।',
    );
  }
  return context.patramText(
    english: 'The PDF merge could not be completed.',
    hindi: 'PDF जोड़ने का कार्य पूरा नहीं हो सका।',
  );
}
