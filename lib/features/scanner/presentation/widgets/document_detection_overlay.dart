import 'package:flutter/material.dart';
import 'package:patram/app/theme/radius.dart';
import 'package:patram/app/theme/spacing.dart';
import 'package:patram/core/localization/patram_localizations.dart';
import 'package:patram/features/scanner/domain/entities/document_detection.dart';
import 'package:patram/features/scanner/domain/entities/document_geometry.dart';

/// Quickly animates stable document corners without continuous pulsing.
class AnimatedDocumentGuide extends StatelessWidget {
  /// Creates the live detection overlay.
  const AnimatedDocumentGuide({
    required this.corners,
    required this.sourceAspectRatio,
    super.key,
  });

  /// Latest stabilized corner proposal.
  final DocumentCorners corners;

  /// Width-to-height ratio of the oriented analysis frame.
  final double sourceAspectRatio;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: TweenAnimationBuilder<DocumentCorners>(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        tween: _DocumentCornersTween(end: corners),
        builder: (context, value, _) {
          return CustomPaint(
            painter: _DetectedCornerPainter(
              corners: value,
              sourceAspectRatio: sourceAspectRatio,
              color: colors.secondary,
              contrastColor: colors.scrim,
            ),
          );
        },
      ),
    );
  }
}

/// Accessible geometric-confidence indicator without a fabricated percentage.
class DetectionConfidenceIndicator extends StatelessWidget {
  /// Creates the indicator for the latest observation.
  const DetectionConfidenceIndicator({required this.detection, super.key});

  /// Latest live detection, or null before the first analyzed frame.
  final DocumentDetection? detection;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final value = detection?.confidence ?? 0;
    final label = switch (detection?.strength) {
      DetectionStrength.strong => context.patramText(
        english: 'Page edges steady',
        hindi: 'पृष्ठ के किनारे स्थिर हैं',
      ),
      DetectionStrength.good => context.patramText(
        english: 'Page edges found',
        hindi: 'पृष्ठ के किनारे मिल गए',
      ),
      DetectionStrength.weak => context.patramText(
        english: 'Adjust page position',
        hindi: 'पृष्ठ की स्थिति ठीक करें',
      ),
      DetectionStrength.searching || null => context.patramText(
        english: 'Finding page edges',
        hindi: 'पृष्ठ के किनारे खोजे जा रहे हैं',
      ),
    };

    return Semantics(
      container: true,
      liveRegion: true,
      label: context.patramText(
        english: 'Document detection',
        hindi: 'दस्तावेज़ पहचान',
      ),
      value: label,
      child: ExcludeSemantics(
        child: Material(
          color: colors.scrim,
          borderRadius: BorderRadius.circular(AppRadius.full),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.xs,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 152),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: colors.onPrimary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  LinearProgressIndicator(
                    value: value,
                    minHeight: AppSpacing.xxs,
                    color: colors.secondary,
                    backgroundColor: colors.onPrimary.withValues(alpha: 0.24),
                    borderRadius: BorderRadius.circular(AppRadius.full),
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

final class _DocumentCornersTween extends Tween<DocumentCorners> {
  _DocumentCornersTween({required super.end});

  @override
  DocumentCorners lerp(double t) {
    return (begin ?? end!).lerp(end!, t);
  }
}

final class _DetectedCornerPainter extends CustomPainter {
  const _DetectedCornerPainter({
    required this.corners,
    required this.sourceAspectRatio,
    required this.color,
    required this.contrastColor,
  });

  final DocumentCorners corners;
  final double sourceAspectRatio;
  final Color color;
  final Color contrastColor;

  @override
  void paint(Canvas canvas, Size size) {
    final sourceSize = Size(sourceAspectRatio, 1);
    final fitted = applyBoxFit(BoxFit.cover, sourceSize, size);
    final imageRect = Alignment.center.inscribe(
      fitted.destination,
      Offset.zero & size,
    );
    final points = corners.points
        .map(
          (point) => Offset(
            imageRect.left + (point.x * imageRect.width),
            imageRect.top + (point.y * imageRect.height),
          ),
        )
        .toList(growable: false);

    final contrastPaint = Paint()
      ..color = contrastColor
      ..strokeWidth = AppSpacing.xxs
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final activePaint = Paint()
      ..color = color
      ..strokeWidth = AppSpacing.optical
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    _drawOpenCorners(canvas, points, contrastPaint);
    _drawOpenCorners(canvas, points, activePaint);
  }

  void _drawOpenCorners(Canvas canvas, List<Offset> points, Paint paint) {
    for (var index = 0; index < points.length; index += 1) {
      final current = points[index];
      final previous = points[(index + points.length - 1) % points.length];
      final next = points[(index + 1) % points.length];
      canvas
        ..drawLine(current, _toward(current, previous), paint)
        ..drawLine(current, _toward(current, next), paint);
    }
  }

  Offset _toward(Offset from, Offset to) {
    final vector = to - from;
    final distance = vector.distance;
    if (distance <= AppSpacing.xl) {
      return to;
    }
    return from + ((vector / distance) * AppSpacing.xl);
  }

  @override
  bool shouldRepaint(_DetectedCornerPainter oldDelegate) {
    return oldDelegate.corners != corners ||
        oldDelegate.sourceAspectRatio != sourceAspectRatio ||
        oldDelegate.color != color ||
        oldDelegate.contrastColor != contrastColor;
  }
}
