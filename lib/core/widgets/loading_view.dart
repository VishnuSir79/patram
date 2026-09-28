import 'package:flutter/material.dart';
import 'package:patram/app/theme/radius.dart';
import 'package:patram/app/theme/spacing.dart';

/// A full-view loading state with a clear assistive-technology announcement.
class LoadingView extends StatelessWidget {
  /// Creates a centered loading state.
  const LoadingView({
    required this.message,
    this.showSkeleton = false,
    super.key,
  });

  /// Progress description shown and announced to the user.
  final String message;

  /// Whether to show content-shaped placeholders beneath the progress label.
  final bool showSkeleton;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Semantics(
          container: true,
          label: message,
          liveRegion: true,
          child: ExcludeSemantics(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(),
                const SizedBox(height: AppSpacing.xl),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
                if (showSkeleton) ...[
                  const SizedBox(height: AppSpacing.xl),
                  const _LoadingSkeleton(),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

final class _LoadingSkeleton extends StatefulWidget {
  const _LoadingSkeleton();

  @override
  State<_LoadingSkeleton> createState() => _LoadingSkeletonState();
}

final class _LoadingSkeletonState extends State<_LoadingSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller
        ..stop()
        ..value = 0;
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppSpacing.maxContentWidth),
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final fill = Color.lerp(
              colors.surfaceContainerLow,
              colors.surfaceContainerHighest,
              _controller.value,
            );
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _SkeletonLine(color: fill!, widthFactor: 1),
                const SizedBox(height: AppSpacing.sm),
                _SkeletonLine(color: fill, widthFactor: 0.78),
                const SizedBox(height: AppSpacing.sm),
                _SkeletonLine(color: fill, widthFactor: 0.56),
              ],
            );
          },
        ),
      ),
    );
  }
}

final class _SkeletonLine extends StatelessWidget {
  const _SkeletonLine({required this.color, required this.widthFactor});

  final Color color;
  final double widthFactor;

  @override
  Widget build(BuildContext context) {
    return FractionallySizedBox(
      alignment: AlignmentDirectional.centerStart,
      widthFactor: widthFactor,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(AppRadius.full),
        ),
        child: const SizedBox(height: AppSpacing.sm),
      ),
    );
  }
}
