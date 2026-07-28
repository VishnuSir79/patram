import 'package:flutter/material.dart';
import 'package:patram/app/theme/spacing.dart';
import 'package:patram/core/localization/patram_localizations.dart';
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
    required this.onReplace,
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

  /// Replaces the selected page through a new approved capture.
  final VoidCallback onReplace;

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
      label: context.patramText(
        english: 'Selected page actions',
        hindi: 'चुने गए पृष्ठ की कार्रवाइयाँ',
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        child: Row(
          children: [
            SecondaryButton(
              label: context.patramText(english: 'Enhance', hindi: 'सुधारें'),
              semanticLabel: context.patramText(
                english: 'Enhance selected page',
                hindi: 'चुने गए पृष्ठ को सुधारें',
              ),
              icon: Icons.tune_rounded,
              expand: false,
              onPressed: onEnhance,
            ),
            const SizedBox(width: AppSpacing.sm),
            SecondaryButton(
              label: context.patramText(
                english: 'Rotate left',
                hindi: 'बाएँ घुमाएँ',
              ),
              semanticLabel: context.patramText(
                english: 'Rotate selected page left',
                hindi: 'चुने गए पृष्ठ को बाएँ घुमाएँ',
              ),
              icon: Icons.rotate_left_rounded,
              expand: false,
              onPressed: onRotateLeft,
            ),
            const SizedBox(width: AppSpacing.sm),
            SecondaryButton(
              label: context.patramText(
                english: 'Rotate right',
                hindi: 'दाएँ घुमाएँ',
              ),
              semanticLabel: context.patramText(
                english: 'Rotate selected page right',
                hindi: 'चुने गए पृष्ठ को दाएँ घुमाएँ',
              ),
              icon: Icons.rotate_right_rounded,
              expand: false,
              onPressed: onRotateRight,
            ),
            const SizedBox(width: AppSpacing.sm),
            SecondaryButton(
              label: context.patramText(english: 'Delete', hindi: 'हटाएँ'),
              semanticLabel: context.patramText(
                english: 'Delete selected page',
                hindi: 'चुना गया पृष्ठ हटाएँ',
              ),
              icon: Icons.delete_outline_rounded,
              expand: false,
              onPressed: onDelete,
            ),
            const SizedBox(width: AppSpacing.sm),
            SecondaryButton(
              label: context.patramText(english: 'Replace', hindi: 'बदलें'),
              semanticLabel: context.patramText(
                english: 'Replace selected page',
                hindi: 'चुना गया पृष्ठ बदलें',
              ),
              icon: Icons.find_replace_rounded,
              expand: false,
              onPressed: onReplace,
            ),
            const SizedBox(width: AppSpacing.sm),
            PopupMenuButton<_SessionPageMenuAction>(
              tooltip: context.patramText(
                english: 'More page actions',
                hindi: 'और पृष्ठ कार्रवाइयाँ',
              ),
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
                  child: _MenuLabel(
                    icon: Icons.copy_rounded,
                    label: context.patramText(
                      english: 'Duplicate page',
                      hindi: 'पृष्ठ की प्रतिलिपि बनाएँ',
                    ),
                  ),
                ),
                PopupMenuItem(
                  value: _SessionPageMenuAction.setCover,
                  enabled: !isCover,
                  child: _MenuLabel(
                    icon: Icons.star_outline_rounded,
                    label: context.patramText(
                      english: 'Set as cover',
                      hindi: 'मुखपृष्ठ बनाएँ',
                    ),
                  ),
                ),
                PopupMenuItem(
                  value: _SessionPageMenuAction.restoreOriginal,
                  enabled: canRestoreOriginal,
                  child: _MenuLabel(
                    icon: Icons.restore_rounded,
                    label: context.patramText(
                      english: 'Restore original',
                      hindi: 'मूल वापस लाएँ',
                    ),
                  ),
                ),
                const PopupMenuDivider(),
                PopupMenuItem(
                  value: _SessionPageMenuAction.clearSession,
                  child: _MenuLabel(
                    icon: Icons.clear_all_rounded,
                    label: context.patramText(
                      english: 'Clear session',
                      hindi: 'सत्र खाली करें',
                    ),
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
