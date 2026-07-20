import 'package:flutter/material.dart';
import 'package:patram/app/theme/spacing.dart';

/// A responsive heading for a distinct content section.
class SectionHeader extends StatelessWidget {
  /// Creates a section heading with optional supporting copy and action.
  const SectionHeader({
    required this.title,
    this.supportingText,
    this.actionLabel,
    this.onAction,
    super.key,
  }) : assert(
         (actionLabel == null) == (onAction == null),
         'actionLabel and onAction must be provided together.',
       );

  /// Section title.
  final String title;

  /// Optional explanation displayed below the title.
  final String? supportingText;

  /// Optional visible label for the section action.
  final String? actionLabel;

  /// Optional section-level action callback.
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(title, style: theme.textTheme.titleLarge),
              ),
              if (supportingText case final text?) ...[
                const SizedBox(height: AppSpacing.xxs),
                Text(text, style: theme.textTheme.bodyMedium),
              ],
            ],
          ),
        ),
        if (actionLabel case final label?) ...[
          const SizedBox(width: AppSpacing.md),
          TextButton(onPressed: onAction, child: Text(label)),
        ],
      ],
    );
  }
}
