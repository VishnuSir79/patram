import 'package:flutter/material.dart';
import 'package:patram/app/theme/spacing.dart';
import 'package:patram/core/localization/patram_localizations.dart';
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
      label: context.patramText(
        english: 'Document filters',
        hindi: 'दस्तावेज़ फ़िल्टर',
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        child: Row(
          children: [
            for (final filter in SessionEnhancementFilter.values) ...[
              ChoiceChip(
                label: Text(enhancementFilterLabel(context, filter)),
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

String enhancementFilterLabel(
  BuildContext context,
  SessionEnhancementFilter filter,
) {
  return switch (filter) {
    SessionEnhancementFilter.original => context.patramText(
      english: 'Original',
      hindi: 'मूल',
    ),
    SessionEnhancementFilter.auto => context.patramText(
      english: 'Auto',
      hindi: 'स्वचालित',
    ),
    SessionEnhancementFilter.magicColor => context.patramText(
      english: 'Magic Color',
      hindi: 'मैजिक कलर',
    ),
    SessionEnhancementFilter.color => context.patramText(
      english: 'Color',
      hindi: 'रंगीन',
    ),
    SessionEnhancementFilter.blackAndWhite => context.patramText(
      english: 'Black & White',
      hindi: 'काला और सफ़ेद',
    ),
    SessionEnhancementFilter.grayscale => context.patramText(
      english: 'Grayscale',
      hindi: 'ग्रे-स्केल',
    ),
    SessionEnhancementFilter.ultra => context.patramText(
      english: 'Ultra',
      hindi: 'अल्ट्रा',
    ),
    SessionEnhancementFilter.photo => context.patramText(
      english: 'Photo',
      hindi: 'फ़ोटो',
    ),
  };
}
