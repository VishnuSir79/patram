import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:patram/app/theme/radius.dart';
import 'package:patram/app/theme/spacing.dart';
import 'package:patram/core/localization/patram_localizations.dart';
import 'package:patram/features/document_session/domain/entities/session_page.dart';
import 'package:patram/features/document_session/domain/repositories/session_image_repository.dart';
import 'package:patram/features/document_session/presentation/widgets/session_image_view.dart';

/// Accessible, reorderable page thumbnail.
class SessionThumbnail extends StatelessWidget {
  /// Creates a page thumbnail.
  const SessionThumbnail({
    required this.page,
    required this.index,
    required this.totalPages,
    required this.isSelected,
    required this.isCover,
    required this.onSelected,
    required this.onMoveEarlier,
    required this.onMoveLater,
    super.key,
  });

  /// Page represented by this thumbnail.
  final SessionPage page;

  /// Zero-based position in the session.
  final int index;

  /// Total number of session pages.
  final int totalPages;

  /// Whether this is the current page.
  final bool isSelected;

  /// Whether this is the session cover.
  final bool isCover;

  /// Selects this page.
  final VoidCallback onSelected;

  /// Moves this page one place earlier.
  final VoidCallback? onMoveEarlier;

  /// Moves this page one place later.
  final VoidCallback? onMoveLater;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final moveEarlier = CustomSemanticsAction(
      label: context.patramText(
        english: 'Move page earlier',
        hindi: 'पृष्ठ पहले ले जाएँ',
      ),
    );
    final moveLater = CustomSemanticsAction(
      label: context.patramText(
        english: 'Move page later',
        hindi: 'पृष्ठ बाद में ले जाएँ',
      ),
    );
    final pageNumber = index + 1;
    final status = [
      if (isSelected)
        context.patramText(english: 'selected', hindi: 'चुना गया'),
      if (isCover) context.patramText(english: 'cover page', hindi: 'मुखपृष्ठ'),
    ].join(', ');
    final label = status.isEmpty
        ? context.patramText(
            english: 'Page $pageNumber of $totalPages',
            hindi: 'पृष्ठ $pageNumber, कुल $totalPages',
          )
        : context.patramText(
            english: 'Page $pageNumber of $totalPages, $status',
            hindi: 'पृष्ठ $pageNumber, कुल $totalPages, $status',
          );

    return Semantics(
      container: true,
      button: true,
      selected: isSelected,
      label: label,
      hint: context.patramText(
        english: 'Tap to select. Long press and drag to reorder.',
        hindi: 'चुनने के लिए टैप करें। क्रम बदलने के लिए देर तक दबाकर खींचें।',
      ),
      onTap: onSelected,
      customSemanticsActions: {
        moveEarlier: ?onMoveEarlier,
        moveLater: ?onMoveLater,
      },
      child: ExcludeSemantics(
        child: CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.enter): onSelected,
            const SingleActivator(LogicalKeyboardKey.space): onSelected,
          },
          child: Focus(
            child: InkWell(
              onTap: onSelected,
              borderRadius: BorderRadius.circular(AppRadius.control),
              child: AnimatedContainer(
                duration: kThemeAnimationDuration,
                width: AppSpacing.hero + AppSpacing.xl,
                padding: const EdgeInsets.all(AppSpacing.xxs),
                decoration: BoxDecoration(
                  color: isSelected
                      ? colors.secondaryContainer
                      : colors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(AppRadius.control),
                  border: Border.all(
                    color: isSelected
                        ? colors.secondary
                        : colors.outlineVariant,
                    width: isSelected
                        ? AppSpacing.optical
                        : AppSpacing.optical / 2,
                  ),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.medium),
                      child: SessionImageView(
                        image: page.currentPreviewImage,
                        variant: SessionImageVariant.thumbnail,
                        quarterTurns: page.rotationMetadata.quarterTurns,
                        semanticLabel: label,
                        fit: BoxFit.cover,
                      ),
                    ),
                    Align(
                      alignment: AlignmentDirectional.bottomStart,
                      child: _ThumbnailBadge(label: '$pageNumber'),
                    ),
                    if (isCover)
                      const Align(
                        alignment: AlignmentDirectional.topEnd,
                        child: _CoverBadge(),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ThumbnailBadge extends StatelessWidget {
  const _ThumbnailBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.scrim,
        borderRadius: BorderRadius.circular(AppRadius.full),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xs,
          vertical: AppSpacing.xxs,
        ),
        child: Text(
          label,
          style: Theme.of(
            context,
          ).textTheme.labelMedium?.copyWith(color: colors.onPrimary),
        ),
      ),
    );
  }
}

class _CoverBadge extends StatelessWidget {
  const _CoverBadge();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.tertiaryContainer,
        shape: BoxShape.circle,
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xxs),
        child: Icon(
          Icons.star_rounded,
          size: AppSpacing.lg,
          color: colors.onTertiaryContainer,
        ),
      ),
    );
  }
}
