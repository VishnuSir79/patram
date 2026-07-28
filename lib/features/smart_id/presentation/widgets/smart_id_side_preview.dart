import 'package:flutter/material.dart';
import 'package:patram/app/theme/radius.dart';
import 'package:patram/app/theme/spacing.dart';
import 'package:patram/core/localization/patram_localizations.dart';
import 'package:patram/features/document_session/domain/repositories/session_image_repository.dart';
import 'package:patram/features/document_session/presentation/widgets/session_image_view.dart';
import 'package:patram/features/smart_id/domain/entities/smart_id_document.dart';

/// Side preview that decodes only the currently rendered bounded image.
class SmartIdSidePreview extends StatelessWidget {
  /// Creates a side preview.
  const SmartIdSidePreview({
    required this.capture,
    required this.selected,
    required this.onSelected,
    super.key,
  });

  /// Independently retained side.
  final SmartIdSideCapture capture;

  /// Whether this side is active for editing.
  final bool selected;

  /// Selects this side.
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final label = capture.side == SmartIdSide.front
        ? context.patramText(english: 'Front', hindi: 'सामने')
        : context.patramText(english: 'Back', hindi: 'पीछे');
    return Semantics(
      button: true,
      selected: selected,
      label: context.patramText(
        english: '$label side preview',
        hindi: '$label भाग का पूर्वावलोकन',
      ),
      onTap: onSelected,
      child: ExcludeSemantics(
        child: Material(
          color: colors.surfaceContainerLowest,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.panel),
            side: BorderSide(
              color: selected ? colors.primary : colors.outlineVariant,
              width: selected ? AppSpacing.optical : 1,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onSelected,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  child: SessionImageView(
                    image: capture.page.currentPreviewImage,
                    variant: SessionImageVariant.thumbnail,
                    quarterTurns: capture.page.rotationMetadata.quarterTurns,
                    semanticLabel: context.patramText(
                      english: '$label side',
                      hindi: '$label भाग',
                    ),
                  ),
                ),
                PositionedDirectional(
                  start: AppSpacing.xs,
                  top: AppSpacing.xs,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(AppRadius.full),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.xs,
                        vertical: AppSpacing.xxs,
                      ),
                      child: Text(
                        label,
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
