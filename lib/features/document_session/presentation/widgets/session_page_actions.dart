import 'package:flutter/material.dart';
import 'package:patram/app/theme/spacing.dart';
import 'package:patram/core/widgets/secondary_button.dart';

/// Secondary operations for the selected session page.
class SessionPageActions extends StatelessWidget {
  /// Creates the action group.
  const SessionPageActions({
    required this.canDuplicate,
    required this.canRestoreOriginal,
    required this.isCover,
    required this.onRotateLeft,
    required this.onRotateRight,
    required this.onEnhance,
    required this.onDelete,
    required this.onDuplicate,
    required this.onSetCover,
    required this.onRestoreOriginal,
    required this.onClearSession,
    super.key,
  });

  /// Whether the 25-page limit allows duplication.
  final bool canDuplicate;

  /// Whether derived metadata can be restored to the original.
  final bool canRestoreOriginal;

  /// Whether the selected page is already the cover.
  final bool isCover;

  /// Rotates the selected page left.
  final VoidCallback onRotateLeft;

  /// Rotates the selected page right.
  final VoidCallback onRotateRight;

  /// Opens the non-destructive enhancement workspace.
  final VoidCallback onEnhance;

  /// Removes the selected page.
  final VoidCallback onDelete;

  /// Duplicates the selected page.
  final VoidCallback onDuplicate;

  /// Sets the selected page as cover.
  final VoidCallback onSetCover;

  /// Restores the selected page's source representation.
  final VoidCallback onRestoreOriginal;

  /// Clears every page as one undoable action.
  final VoidCallback onClearSession;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: 'Selected page actions',
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        child: Row(
          children: [
            SecondaryButton(
              label: 'Enhance',
              semanticLabel: 'Enhance selected page',
              icon: Icons.tune_rounded,
              expand: false,
              onPressed: onEnhance,
            ),
            const SizedBox(width: AppSpacing.sm),
            SecondaryButton(
              label: 'Rotate left',
              semanticLabel: 'Rotate selected page left',
              icon: Icons.rotate_left_rounded,
              expand: false,
              onPressed: onRotateLeft,
            ),
            const SizedBox(width: AppSpacing.sm),
            SecondaryButton(
              label: 'Rotate right',
              semanticLabel: 'Rotate selected page right',
              icon: Icons.rotate_right_rounded,
              expand: false,
              onPressed: onRotateRight,
            ),
            const SizedBox(width: AppSpacing.sm),
            SecondaryButton(
              label: 'Delete',
              semanticLabel: 'Delete selected page',
              icon: Icons.delete_outline_rounded,
              expand: false,
              onPressed: onDelete,
            ),
            const SizedBox(width: AppSpacing.sm),
            PopupMenuButton<_SessionPageMenuAction>(
              tooltip: 'More page actions',
              icon: const Icon(Icons.more_horiz_rounded),
              onSelected: (action) {
                switch (action) {
                  case _SessionPageMenuAction.duplicate:
                    onDuplicate();
                  case _SessionPageMenuAction.setCover:
                    onSetCover();
                  case _SessionPageMenuAction.restoreOriginal:
                    onRestoreOriginal();
                  case _SessionPageMenuAction.clearSession:
                    onClearSession();
                }
              },
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: _SessionPageMenuAction.duplicate,
                  enabled: canDuplicate,
                  child: const _MenuLabel(
                    icon: Icons.copy_rounded,
                    label: 'Duplicate page',
                  ),
                ),
                PopupMenuItem(
                  value: _SessionPageMenuAction.setCover,
                  enabled: !isCover,
                  child: const _MenuLabel(
                    icon: Icons.star_outline_rounded,
                    label: 'Set as cover',
                  ),
                ),
                PopupMenuItem(
                  value: _SessionPageMenuAction.restoreOriginal,
                  enabled: canRestoreOriginal,
                  child: const _MenuLabel(
                    icon: Icons.restore_rounded,
                    label: 'Restore original',
                  ),
                ),
                const PopupMenuDivider(),
                const PopupMenuItem(
                  value: _SessionPageMenuAction.clearSession,
                  child: _MenuLabel(
                    icon: Icons.clear_all_rounded,
                    label: 'Clear session',
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

enum _SessionPageMenuAction {
  duplicate,
  setCover,
  restoreOriginal,
  clearSession,
}

class _MenuLabel extends StatelessWidget {
  const _MenuLabel({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon),
        const SizedBox(width: AppSpacing.sm),
        Flexible(child: Text(label)),
      ],
    );
  }
}
