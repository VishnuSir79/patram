import 'package:flutter/material.dart';
import 'package:patram/app/theme/spacing.dart';

/// Patram's standard Material 3 top app bar.
class PatramAppBar extends StatelessWidget implements PreferredSizeWidget {
  /// Creates a top app bar with an accessible route heading.
  const PatramAppBar({
    required this.title,
    this.actions = const [],
    this.leading,
    this.automaticallyImplyLeading = true,
    super.key,
  });

  /// Visible route title.
  final String title;

  /// Trailing app-bar actions.
  final List<Widget> actions;

  /// Optional leading navigation or contextual control.
  final Widget? leading;

  /// Whether Material should infer a leading navigation control.
  final bool automaticallyImplyLeading;

  @override
  Size get preferredSize => const Size.fromHeight(AppSpacing.hero);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      toolbarHeight: preferredSize.height,
      automaticallyImplyLeading: automaticallyImplyLeading,
      leading: leading,
      title: Semantics(header: true, namesRoute: true, child: Text(title)),
      actions: [
        ...actions,
        const SizedBox(width: AppSpacing.xs),
      ],
    );
  }
}
