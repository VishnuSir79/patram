import 'package:flutter/material.dart';
import 'package:patram/app/theme/radius.dart';
import 'package:patram/app/theme/spacing.dart';
import 'package:patram/core/localization/patram_localizations.dart';
import 'package:patram/features/document_session/domain/entities/session_image.dart';
import 'package:patram/features/document_session/domain/entities/session_page.dart';
import 'package:patram/features/document_session/domain/repositories/session_image_repository.dart';
import 'package:patram/features/document_session/presentation/widgets/session_image_view.dart';
import 'package:patram/features/image_enhancement/presentation/providers/image_enhancement_state.dart';
import 'package:patram/features/image_enhancement/presentation/widgets/enhancement_filter_selector.dart';

/// Live preview with a non-destructive press-and-hold comparison gesture.
class EnhancementPreviewSurface extends StatelessWidget {
  /// Creates the preview surface.
  const EnhancementPreviewSurface({
    required this.page,
    required this.pageNumber,
    required this.state,
    required this.onShowOriginalChanged,
    super.key,
  });

  /// Selected session page.
  final SessionPage page;

  /// One-based page number used by accessibility labels.
  final int pageNumber;

  /// Current editor state.
  final ImageEnhancementState state;

  /// Handles comparison gesture changes.
  final ValueChanged<bool> onShowOriginalChanged;

  @override
  Widget build(BuildContext context) {
    final filterLabel = enhancementFilterLabel(context, state.selectedFilter);
    return Semantics(
      image: true,
      label: context.patramText(
        english: '$filterLabel preview for page $pageNumber',
        hindi: 'पृष्ठ $pageNumber का $filterLabel पूर्वावलोकन',
      ),
      hint: context.patramText(
        english: 'Press and hold to show the image before enhancement',
        hindi: 'सुधार से पहले की छवि देखने के लिए दबाकर रखें',
      ),
      child: ExcludeSemantics(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onLongPressStart: (_) => onShowOriginalChanged(true),
          onLongPressEnd: (_) => onShowOriginalChanged(false),
          onLongPressCancel: () => onShowOriginalChanged(false),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(AppRadius.panel),
              border: Border.all(
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.panel),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _PreviewImage(page: page, state: state),
                  if (state.status == ImageEnhancementStatus.renderingPreview)
                    ColoredBox(
                      color: Theme.of(
                        context,
                      ).colorScheme.scrim.withValues(alpha: 0.24),
                      child: const Center(
                        child: SizedBox.square(
                          dimension: AppSpacing.xl,
                          child: CircularProgressIndicator(
                            strokeWidth: AppSpacing.optical,
                          ),
                        ),
                      ),
                    ),
                  PositionedDirectional(
                    top: AppSpacing.sm,
                    start: AppSpacing.sm,
                    child: _PreviewLabel(
                      label: state.isShowingOriginal
                          ? context.patramText(english: 'Before', hindi: 'पहले')
                          : filterLabel,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PreviewImage extends StatelessWidget {
  const _PreviewImage({required this.page, required this.state});

  final SessionPage page;
  final ImageEnhancementState state;

  @override
  Widget build(BuildContext context) {
    if (state.isShowingOriginal ||
        state.selectedFilter == SessionEnhancementFilter.original) {
      return _SessionPreview(
        image: page.enhancementSourceImage,
        quarterTurns: page.rotationMetadata.quarterTurns,
      );
    }
    final bytes = state.previewBytes;
    if (bytes != null) {
      return RotatedBox(
        quarterTurns: page.rotationMetadata.quarterTurns,
        child: Image.memory(
          bytes,
          fit: BoxFit.contain,
          gaplessPlayback: true,
          filterQuality: FilterQuality.medium,
          excludeFromSemantics: true,
        ),
      );
    }
    final appliedOutput = page.enhancementMetadata.outputImage;
    if (state.selectedFilter == page.enhancementMetadata.filter &&
        appliedOutput != null) {
      return _SessionPreview(
        image: appliedOutput,
        quarterTurns: page.rotationMetadata.quarterTurns,
      );
    }
    return _SessionPreview(
      image: page.enhancementSourceImage,
      quarterTurns: page.rotationMetadata.quarterTurns,
    );
  }
}

class _SessionPreview extends StatelessWidget {
  const _SessionPreview({required this.image, required this.quarterTurns});

  final SessionImageReference image;
  final int quarterTurns;

  @override
  Widget build(BuildContext context) {
    return SessionImageView(
      image: image,
      variant: SessionImageVariant.preview,
      quarterTurns: quarterTurns,
      semanticLabel: context.patramText(
        english: 'Document preview',
        hindi: 'दस्तावेज़ पूर्वावलोकन',
      ),
    );
  }
}

class _PreviewLabel extends StatelessWidget {
  const _PreviewLabel({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.inverseSurface,
        borderRadius: BorderRadius.circular(AppRadius.full),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xxs,
        ),
        child: Text(
          label,
          style: Theme.of(
            context,
          ).textTheme.labelMedium?.copyWith(color: colors.onInverseSurface),
        ),
      ),
    );
  }
}
