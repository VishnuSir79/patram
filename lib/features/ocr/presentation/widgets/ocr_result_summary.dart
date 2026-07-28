import 'package:flutter/material.dart';
import 'package:patram/app/theme/radius.dart';
import 'package:patram/app/theme/spacing.dart';
import 'package:patram/core/localization/patram_localizations.dart';
import 'package:patram/features/ocr/domain/entities/ocr_document.dart';

/// Compact, content-private summary of a completed OCR document.
class OcrResultSummary extends StatelessWidget {
  /// Creates a result summary.
  const OcrResultSummary({required this.document, super.key});

  /// Completed OCR document.
  final OcrDocument document;

  @override
  Widget build(BuildContext context) {
    final pages = document.orderedPages;
    final languages =
        pages
            .expand((page) => page.detectedLanguages)
            .toSet()
            .toList(growable: false)
          ..sort();
    final languageSummary = languages.isEmpty
        ? context.patramText(
            english: 'Language metadata unavailable',
            hindi: 'भाषा की जानकारी उपलब्ध नहीं है',
          )
        : context.patramText(
            english: 'Languages: ${languages.join(', ')}',
            hindi: 'भाषाएँ: ${languages.join(', ')}',
          );
    final theme = Theme.of(context);

    return Semantics(
      container: true,
      label: context.patramText(
        english: '${pages.length} pages ready. $languageSummary.',
        hindi: '${pages.length} पृष्ठ तैयार हैं। $languageSummary।',
      ),
      child: ExcludeSemantics(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(AppRadius.panel),
            border: Border.all(color: theme.colorScheme.outlineVariant),
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.patramText(
                    english: '${pages.length} pages ready',
                    hindi: '${pages.length} पृष्ठ तैयार हैं',
                  ),
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(languageSummary, style: theme.textTheme.bodyMedium),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
