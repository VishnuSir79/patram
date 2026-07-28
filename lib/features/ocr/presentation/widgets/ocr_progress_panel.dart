import 'package:flutter/material.dart';
import 'package:patram/app/theme/radius.dart';
import 'package:patram/app/theme/spacing.dart';
import 'package:patram/core/localization/patram_localizations.dart';

/// Accessible progress summary for a page-ordered OCR queue.
class OcrProgressPanel extends StatelessWidget {
  /// Creates an OCR progress panel.
  const OcrProgressPanel({
    required this.currentPageNumber,
    required this.totalPages,
    required this.completedPages,
    required this.progress,
    required this.isCancelling,
    super.key,
  });

  /// One-based active page number, when a page is active.
  final int? currentPageNumber;

  /// Total approved pages.
  final int totalPages;

  /// Pages completed in the current pass.
  final int completedPages;

  /// Overall progress from zero to one.
  final double progress;

  /// Whether cancellation is waiting for the active boundary.
  final bool isCancelling;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final pageNumber = currentPageNumber;
    final status = isCancelling
        ? context.patramText(
            english: 'Stopping text recognition',
            hindi: 'टेक्स्ट पहचान रोकी जा रही है',
          )
        : pageNumber == null
        ? context.patramText(
            english: 'Preparing pages',
            hindi: 'पृष्ठ तैयार किए जा रहे हैं',
          )
        : context.patramText(
            english: 'Reading page $pageNumber of $totalPages',
            hindi: 'पृष्ठ $pageNumber, कुल $totalPages पढ़ा जा रहा है',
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
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.primaryContainer,
                      borderRadius: BorderRadius.circular(AppRadius.full),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Icon(
                        Icons.document_scanner_outlined,
                        color: colors.onPrimaryContainer,
                      ),
                    ),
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
                    english: '$completedPages of $totalPages pages complete',
                    hindi: '$totalPages में से $completedPages पृष्ठ पूरे',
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
