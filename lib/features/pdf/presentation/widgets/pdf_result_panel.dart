import 'package:flutter/material.dart';
import 'package:patram/app/theme/radius.dart';
import 'package:patram/app/theme/spacing.dart';
import 'package:patram/core/localization/patram_localizations.dart';
import 'package:patram/features/pdf/domain/entities/pdf_export.dart';

/// Privacy-forward summary of a generated in-memory PDF.
class PdfResultPanel extends StatelessWidget {
  /// Creates a PDF result panel.
  const PdfResultPanel({required this.artifact, super.key});

  /// Generated PDF awaiting explicit handoff.
  final PdfArtifact artifact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final megabytes = artifact.byteSize / (1024 * 1024);
    final size = megabytes >= 1
        ? '${megabytes.toStringAsFixed(1)} MB'
        : '${(artifact.byteSize / 1024).round()} KB';
    return Semantics(
      container: true,
      liveRegion: true,
      label: context.patramText(
        english:
            'PDF ready. ${artifact.pageCount} pages. File size $size. External copies are outside Patram protection.',
        hindi:
            'PDF तैयार है। ${artifact.pageCount} पृष्ठ। फ़ाइल आकार $size। बाहरी प्रतियाँ Patram की सुरक्षा से बाहर हैं।',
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
              children: [
                Icon(
                  Icons.check_circle_outline_rounded,
                  color: colors.primary,
                  size: AppSpacing.hero,
                ),
                const SizedBox(height: AppSpacing.lg),
                Text(
                  context.patramText(
                    english: 'PDF ready',
                    hindi: 'PDF तैयार है',
                  ),
                  style: theme.textTheme.headlineSmall,
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  context.patramText(
                    english: '${artifact.pageCount} pages · $size',
                    hindi: '${artifact.pageCount} पृष्ठ · $size',
                  ),
                  style: theme.textTheme.bodyLarge,
                ),
                const SizedBox(height: AppSpacing.lg),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.secondaryContainer,
                    borderRadius: BorderRadius.circular(AppRadius.control),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.privacy_tip_outlined,
                          color: colors.onSecondaryContainer,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            context.patramText(
                              english:
                                  'After sharing or printing, the copy is outside Patram’s protection and deletion control.',
                              hindi:
                                  'साझा या प्रिंट करने के बाद प्रति Patram की सुरक्षा और हटाने के नियंत्रण से बाहर होगी।',
                            ),
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: colors.onSecondaryContainer,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
