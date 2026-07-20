import 'package:flutter/material.dart';
import 'package:patram/app/theme/radius.dart';
import 'package:patram/app/theme/spacing.dart';

/// A responsive library item for one saved document.
///
/// The card accepts presentation-ready strings so it does not depend on a
/// feature model or persistence type.
class DocumentCard extends StatelessWidget {
  /// Creates a document summary card.
  const DocumentCard({
    required this.title,
    this.supportingText,
    this.metadata,
    this.onTap,
    this.selected = false,
    this.semanticLabel,
    super.key,
  });

  /// User-visible document title.
  final String title;

  /// Optional searchable text preview or supporting description.
  final String? supportingText;

  /// Optional concise metadata such as page count or modified date.
  final String? metadata;

  /// Called when the user opens the document.
  final VoidCallback? onTap;

  /// Whether this document is selected in a multi-select context.
  final bool selected;

  /// Optional consolidated screen-reader description.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantics =
        semanticLabel ??
        <String>[
          title,
          ?supportingText,
          ?metadata,
        ].map(_withoutTerminalPunctuation).join('. ');

    return Semantics(
      button: onTap != null,
      container: true,
      enabled: onTap == null ? null : true,
      label: semantics,
      onTap: onTap,
      selected: selected,
      child: ExcludeSemantics(
        child: Card(
          color: selected ? colors.primaryContainer : null,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(AppRadius.panel),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: AppSpacing.target,
                    height: AppSpacing.hero,
                    decoration: BoxDecoration(
                      color: selected
                          ? colors.surface
                          : colors.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(AppRadius.control),
                    ),
                    child: Icon(
                      Icons.description_outlined,
                      color: selected
                          ? colors.onPrimaryContainer
                          : colors.primary,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium,
                        ),
                        if (supportingText case final text?) ...[
                          const SizedBox(height: AppSpacing.xxs),
                          Text(
                            text,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium,
                          ),
                        ],
                        if (metadata case final text?) ...[
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            text,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelMedium,
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (onTap != null) ...[
                    const SizedBox(width: AppSpacing.xs),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: colors.onSurfaceVariant,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

final _terminalPunctuation = RegExp(r'[.!?,;:]+$');

String _withoutTerminalPunctuation(String value) {
  return value.trim().replaceFirst(_terminalPunctuation, '');
}
