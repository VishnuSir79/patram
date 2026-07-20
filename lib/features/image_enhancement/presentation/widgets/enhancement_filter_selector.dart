import 'package:flutter/material.dart';
import 'package:patram/app/theme/spacing.dart';
import 'package:patram/features/document_session/domain/entities/session_image.dart';

/// Horizontally scrollable, accessible selector for stable filter presets.
class EnhancementFilterSelector extends StatelessWidget {
  /// Creates the selector.
  const EnhancementFilterSelector({
    required this.selectedFilter,
    required this.enabled,
    required this.onSelected,
    super.key,
  });

  /// Currently previewed filter.
  final SessionEnhancementFilter selectedFilter;

  /// Whether filter changes are accepted.
  final bool enabled;

  /// Handles one user-selected filter.
  final ValueChanged<SessionEnhancementFilter> onSelected;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: 'Document filters',
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        child: Row(
          children: [
            for (final filter in SessionEnhancementFilter.values) ...[
              ChoiceChip(
                label: Text(_label(filter)),
                selected: selectedFilter == filter,
                onSelected: enabled
                    ? (selected) {
                        if (selected) {
                          onSelected(filter);
                        }
                      }
                    : null,
              ),
              if (filter != SessionEnhancementFilter.values.last)
                const SizedBox(width: AppSpacing.xs),
            ],
          ],
        ),
      ),
    );
  }
}

String enhancementFilterLabel(SessionEnhancementFilter filter) {
  return _label(filter);
}

String _label(SessionEnhancementFilter filter) {
  return switch (filter) {
    SessionEnhancementFilter.original => 'Original',
    SessionEnhancementFilter.auto => 'Auto',
    SessionEnhancementFilter.magicColor => 'Magic Color',
    SessionEnhancementFilter.color => 'Color',
    SessionEnhancementFilter.blackAndWhite => 'Black & White',
    SessionEnhancementFilter.grayscale => 'Grayscale',
    SessionEnhancementFilter.photo => 'Photo',
  };
}
