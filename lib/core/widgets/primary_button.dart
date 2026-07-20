import 'package:flutter/material.dart';
import 'package:patram/app/theme/spacing.dart';

/// The primary action control for a screen, dialog, or focused workflow step.
class PrimaryButton extends StatelessWidget {
  /// Creates a primary Material 3 button.
  const PrimaryButton({
    required this.label,
    required this.onPressed,
    this.icon,
    this.semanticLabel,
    this.loadingSemanticLabel = 'In progress',
    this.isLoading = false,
    this.expand = true,
    super.key,
  });

  /// Visible action label.
  final String label;

  /// Action callback. A null value renders the control disabled.
  final VoidCallback? onPressed;

  /// Optional leading icon.
  final IconData? icon;

  /// Optional screen-reader label when the visible label lacks context.
  final String? semanticLabel;

  /// Screen-reader status announced while [isLoading] is true.
  final String loadingSemanticLabel;

  /// Whether to replace the button content with a progress indicator.
  final bool isLoading;

  /// Whether the button fills the available horizontal space.
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final effectiveOnPressed = isLoading ? null : onPressed;
    final content = isLoading
        ? SizedBox.square(
            dimension: AppSpacing.xl,
            child: CircularProgressIndicator(
              color: Theme.of(context).colorScheme.onPrimary,
              strokeWidth: AppSpacing.optical,
            ),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon case final icon?) ...[
                Icon(icon),
                const SizedBox(width: AppSpacing.xs),
              ],
              Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
            ],
          );
    final button = FilledButton(onPressed: effectiveOnPressed, child: content);

    return Semantics(
      button: true,
      enabled: effectiveOnPressed != null,
      label: semanticLabel ?? label,
      liveRegion: isLoading,
      onTap: effectiveOnPressed,
      value: isLoading ? loadingSemanticLabel : null,
      child: ExcludeSemantics(
        child: expand
            ? SizedBox(width: double.infinity, child: button)
            : button,
      ),
    );
  }
}
