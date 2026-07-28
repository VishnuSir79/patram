import 'package:flutter/material.dart';
import 'package:patram/app/theme/radius.dart';
import 'package:patram/app/theme/spacing.dart';
import 'package:patram/core/localization/patram_localizations.dart';

/// Accessible page-bounded PDF generation progress.
class PdfProgressPanel extends StatelessWidget {
  /// Creates a PDF progress panel.
  const PdfProgressPanel({
    required this.currentPageNumber,
    required this.completedPages,
    required this.totalPages,
    required this.progress,
    required this.isCancelling,
    super.key,
  });

  final int? currentPageNumber;
  final int completedPages;
  final int totalPages;
  final double progress;
  final bool isCancelling;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final page = currentPageNumber;
    final status = isCancelling
        ? context.patramText(
            english: 'Stopping PDF generation',
            hindi: 'PDF बनाना रोका जा रहा है',
          )
        : page == null
        ? context.patramText(
            english: 'Preparing PDF',
            hindi: 'PDF तैयार हो रहा है',
          )
        : context.patramText(
            english: 'Composing page $page of $totalPages',
            hindi: 'पृष्ठ $page, कुल $totalPages संयोजित हो रहा है',
          );
    final percent = (progress * 100).round();
    return Semantics(
      container: true,
      liveRegion: true,
      label: context.patramText(
        english: '$status. $percent percent complete.',
        hindi: '$status। $percent प्रतिशत पूरा।',
      ),
      child: ExcludeSemantics(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.surfaceContainerLow,
            borderRadius: BorderRadius.circular(AppRadius.panel),
            border: Border.all(color: colors.outlineVariant),
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  child: Icon(
                    Icons.picture_as_pdf_outlined,
                    color: colors.primary,
                    size: AppSpacing.hero,
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                Text(
                  status,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  context.patramText(
                    english: '$completedPages of $totalPages pages composed',
                    hindi: '$totalPages में से $completedPages पृष्ठ संयोजित',
                  ),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: AppSpacing.xl),
                LinearProgressIndicator(value: progress),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  '$percent%',
                  textAlign: TextAlign.end,
                  style: theme.textTheme.labelLarge,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
