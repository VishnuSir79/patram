import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:patram/app/theme/spacing.dart';
import 'package:patram/features/document_session/domain/entities/session_image.dart';
import 'package:patram/features/document_session/domain/repositories/session_image_repository.dart';
import 'package:patram/features/document_session/presentation/providers/document_session_provider.dart';

/// Lazily renders one bounded page derivative without filesystem access in UI.
class SessionImageView extends ConsumerWidget {
  /// Creates an image view.
  const SessionImageView({
    required this.image,
    required this.variant,
    required this.quarterTurns,
    required this.semanticLabel,
    this.fit = BoxFit.contain,
    super.key,
  });

  /// Immutable source requested from the image repository.
  final SessionImageReference image;

  /// Thumbnail or large-preview decode budget.
  final SessionImageVariant variant;

  /// Clockwise display rotation.
  final int quarterTurns;

  /// Contextual TalkBack label.
  final String semanticLabel;

  /// Image fit inside the available viewport.
  final BoxFit fit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final request = SessionImageRequest(image: image, variant: variant);
    final result = ref.watch(sessionImageBytesProvider(request));
    return Semantics(
      image: true,
      label: semanticLabel,
      child: ExcludeSemantics(
        child: result.when(
          loading: () => const Center(
            child: SizedBox.square(
              dimension: AppSpacing.xl,
              child: CircularProgressIndicator(strokeWidth: AppSpacing.optical),
            ),
          ),
          error: (_, _) => Center(
            child: Icon(
              Icons.broken_image_outlined,
              color: Theme.of(context).colorScheme.error,
            ),
          ),
          data: (bytes) => RotatedBox(
            quarterTurns: quarterTurns,
            child: Image.memory(
              bytes,
              fit: fit,
              gaplessPlayback: true,
              filterQuality: variant == SessionImageVariant.thumbnail
                  ? FilterQuality.low
                  : FilterQuality.medium,
              excludeFromSemantics: true,
            ),
          ),
        ),
      ),
    );
  }
}
