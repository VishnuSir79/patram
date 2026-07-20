import 'package:flutter/material.dart';
import 'package:patram/app/theme/radius.dart';
import 'package:patram/app/theme/spacing.dart';
import 'package:patram/core/widgets/secondary_button.dart';

/// A recoverable full-view error state that preserves clear next steps.
class ErrorView extends StatelessWidget {
  /// Creates an error state with an optional retry action.
  const ErrorView({
    required this.title,
    required this.message,
    this.retryLabel,
    this.onRetry,
    this.semanticLabel,
    super.key,
  }) : assert(
         (retryLabel == null) == (onRetry == null),
         'retryLabel and onRetry must be provided together.',
       );

  /// Short consequence-first error heading.
  final String title;

  /// Clear explanation that avoids exposing internal exception details.
  final String message;

  /// Optional visible label for the recovery action.
  final String? retryLabel;

  /// Optional user-initiated recovery callback.
  final VoidCallback? onRetry;

  /// Optional consolidated announcement for assistive technologies.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              container: true,
              label: semanticLabel ?? '$title. $message',
              liveRegion: true,
              child: ExcludeSemantics(
                child: Column(
                  children: [
                    Container(
                      width: AppSpacing.hero,
                      height: AppSpacing.hero,
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      decoration: BoxDecoration(
                        color: colors.errorContainer,
                        borderRadius: BorderRadius.circular(AppRadius.panel),
                      ),
                      child: Icon(
                        Icons.error_outline_rounded,
                        color: colors.onErrorContainer,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleLarge,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: AppSpacing.maxContentWidth,
                      ),
                      child: Text(
                        message,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (retryLabel case final label?) ...[
              const SizedBox(height: AppSpacing.xl),
              SecondaryButton(label: label, onPressed: onRetry, expand: false),
            ],
          ],
        ),
      ),
    );
  }
}
