import 'package:flutter/material.dart';
import 'package:patram/app/theme/radius.dart';
import 'package:patram/app/theme/spacing.dart';

/// A calm, centered state for a valid view that currently has no content.
class EmptyState extends StatelessWidget {
  /// Creates an empty state with an optional recovery or creation action.
  const EmptyState({
    required this.icon,
    required this.title,
    required this.message,
    this.action,
    this.semanticLabel,
    super.key,
  });

  /// Icon that identifies the type of absent content.
  final IconData icon;

  /// Short state heading.
  final String title;

  /// Explanation or suggested next step.
  final String message;

  /// Optional action placed below the explanation.
  final Widget? action;

  /// Optional consolidated announcement for assistive technologies.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              container: true,
              label: semanticLabel ?? '$title. $message',
              child: ExcludeSemantics(
                child: Column(
                  children: [
                    Container(
                      width: AppSpacing.hero,
                      height: AppSpacing.hero,
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      decoration: BoxDecoration(
                        color: colors.primaryContainer,
                        borderRadius: BorderRadius.circular(AppRadius.panel),
                        border: Border.all(color: colors.outlineVariant),
                      ),
                      child: Icon(icon, color: colors.onPrimaryContainer),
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
            if (action case final action?) ...[
              const SizedBox(height: AppSpacing.xl),
              action,
            ],
          ],
        ),
      ),
    );
  }
}
