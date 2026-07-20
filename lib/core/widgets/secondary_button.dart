import 'package:flutter/material.dart';
import 'package:patram/app/theme/radius.dart';
import 'package:patram/app/theme/spacing.dart';

/// A lower-emphasis action that complements, but does not compete with, a
/// primary action.
class SecondaryButton extends StatelessWidget {
  /// Creates a secondary Material 3 outlined button.
  const SecondaryButton({
    required this.label,
    required this.onPressed,
    this.icon,
    this.semanticLabel,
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

  /// Whether the button fills the available horizontal space.
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final button = OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(AppSpacing.target, AppSpacing.target),
        side: BorderSide(color: theme.colorScheme.outline),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.control),
        ),
        textStyle: theme.textTheme.labelLarge,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon case final icon?) ...[
            Icon(icon),
            const SizedBox(width: AppSpacing.xs),
          ],
          Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
        ],
      ),
    );

    return Semantics(
      button: true,
      enabled: onPressed != null,
      label: semanticLabel ?? label,
      onTap: onPressed,
      child: ExcludeSemantics(
        child: expand
            ? SizedBox(width: double.infinity, child: button)
            : button,
      ),
    );
  }
}
