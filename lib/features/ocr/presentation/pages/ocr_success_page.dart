import 'package:flutter/material.dart';
import 'package:patram/app/theme/radius.dart';
import 'package:patram/app/theme/spacing.dart';
import 'package:patram/core/localization/patram_localizations.dart';
import 'package:patram/core/widgets/patram_app_bar.dart';
import 'package:patram/core/widgets/patram_scaffold.dart';
import 'package:patram/core/widgets/primary_button.dart';
import 'package:patram/core/widgets/secondary_button.dart';
import 'package:patram/features/ocr/domain/entities/ocr_document.dart';
import 'package:patram/features/ocr/presentation/widgets/ocr_result_summary.dart';

/// Confirms that every page has separately stored, editable OCR text.
class OcrSuccessPage extends StatelessWidget {
  /// Creates the completed OCR screen.
  const OcrSuccessPage({
    required this.document,
    required this.onCreatePdf,
    required this.onBackToPages,
    this.onReviewText,
    super.key,
  });

  /// Completed OCR document.
  final OcrDocument document;

  /// Continues to user-controlled PDF export settings.
  final VoidCallback onCreatePdf;

  /// Opens the required reviewable and editable text step.
  final VoidCallback? onReviewText;

  /// Returns to the non-destructive page review step.
  final VoidCallback onBackToPages;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return PatramScaffold(
      appBar: PatramAppBar(
        title: context.patramText(
          english: 'Text Ready',
          hindi: 'टेक्स्ट तैयार है',
        ),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxl),
          child: Column(
            children: [
              Semantics(
                label: context.patramText(
                  english: 'Text recognition completed successfully',
                  hindi: 'टेक्स्ट पहचान सफलतापूर्वक पूरी हुई',
                ),
                liveRegion: true,
                child: ExcludeSemantics(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.primaryContainer,
                      borderRadius: BorderRadius.circular(AppRadius.full),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Icon(
                        Icons.check_rounded,
                        color: colors.onPrimaryContainer,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              Text(
                context.patramText(
                  english: 'Your text is ready',
                  hindi: 'आपका टेक्स्ट तैयार है',
                ),
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineSmall,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                context.patramText(
                  english:
                      'The recognized text is stored separately from your images and can be edited without changing them.',
                  hindi:
                      'पहचाना गया टेक्स्ट छवियों से अलग रखा जाता है और छवियाँ बदले बिना संपादित किया जा सकता है।',
                ),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyLarge,
              ),
              const SizedBox(height: AppSpacing.xl),
              OcrResultSummary(document: document),
              const SizedBox(height: AppSpacing.xl),
              PrimaryButton(
                label: context.patramText(
                  english: 'Review & Edit Text',
                  hindi: 'टेक्स्ट जाँचें और संपादित करें',
                ),
                icon: Icons.edit_note_rounded,
                onPressed: onReviewText ?? onCreatePdf,
              ),
              const SizedBox(height: AppSpacing.sm),
              SecondaryButton(
                label: context.patramText(
                  english: 'Create PDF',
                  hindi: 'PDF बनाएँ',
                ),
                icon: Icons.picture_as_pdf_outlined,
                onPressed: onCreatePdf,
              ),
              const SizedBox(height: AppSpacing.sm),
              SecondaryButton(
                label: context.patramText(
                  english: 'Back to Pages',
                  hindi: 'पृष्ठों पर लौटें',
                ),
                icon: Icons.arrow_back_rounded,
                onPressed: onBackToPages,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
