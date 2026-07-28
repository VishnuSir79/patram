import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:patram/app/theme/spacing.dart';
import 'package:patram/core/localization/patram_localizations.dart';
import 'package:patram/features/scanner/domain/entities/document_geometry.dart';
import 'package:patram/features/scanner/domain/entities/prepared_page.dart';

/// Bounded image preview with draggable and keyboard-accessible crop corners.
class DocumentCropEditor extends StatelessWidget {
  /// Creates the manual crop editor.
  const DocumentCropEditor({
    required this.draft,
    required this.onCornerChanged,
    super.key,
  });

  /// Current original-preserving review state.
  final CropReviewDraft draft;

  /// Called when a corner is moved in normalized oriented coordinates.
  final void Function(DocumentCorner corner, NormalizedPoint point)
  onCornerChanged;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ColoredBox(
      color: colors.scrim,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final availableSize = constraints.biggest;
          final sourceSize = Size(
            draft.orientedImageSize.width.toDouble(),
            draft.orientedImageSize.height.toDouble(),
          );
          final fitted = applyBoxFit(BoxFit.contain, sourceSize, availableSize);
          final imageRect = Alignment.center.inscribe(
            fitted.destination,
            Offset.zero & availableSize,
          );

          return Stack(
            fit: StackFit.expand,
            children: [
              Positioned.fromRect(
                rect: imageRect,
                child: RotatedBox(
                  quarterTurns: draft.quarterTurns,
                  child: Image.memory(
                    draft.analysis.previewBytes,
                    fit: BoxFit.fill,
                    gaplessPlayback: true,
                    filterQuality: FilterQuality.medium,
                    excludeFromSemantics: true,
                  ),
                ),
              ),
              ExcludeSemantics(
                child: CustomPaint(
                  painter: _ManualCropPainter(
                    imageRect: imageRect,
                    corners: draft.corners,
                    lineColor: colors.secondary,
                    scrimColor: colors.scrim.withValues(alpha: 0.54),
                  ),
                ),
              ),
              for (final corner in DocumentCorner.values)
                _positionedHandle(
                  context,
                  corner: corner,
                  imageRect: imageRect,
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _positionedHandle(
    BuildContext context, {
    required DocumentCorner corner,
    required Rect imageRect,
  }) {
    final point = draft.corners.pointFor(corner);
    return Positioned(
      left:
          imageRect.left +
          (point.x * imageRect.width) -
          (AppSpacing.target / 2),
      top:
          imageRect.top +
          (point.y * imageRect.height) -
          (AppSpacing.target / 2),
      child: _CropHandle(
        corner: corner,
        point: point,
        onDelta: (delta) {
          onCornerChanged(
            corner,
            NormalizedPoint.clamped(
              x: point.x + (delta.dx / imageRect.width),
              y: point.y + (delta.dy / imageRect.height),
            ),
          );
        },
      ),
    );
  }
}

class _CropHandle extends StatelessWidget {
  const _CropHandle({
    required this.corner,
    required this.point,
    required this.onDelta,
  });

  final DocumentCorner corner;
  final NormalizedPoint point;
  final ValueChanged<Offset> onDelta;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final label = switch (corner) {
      DocumentCorner.topLeft => context.patramText(
        english: 'Top left crop corner',
        hindi: 'ऊपरी बायाँ क्रॉप कोना',
      ),
      DocumentCorner.topRight => context.patramText(
        english: 'Top right crop corner',
        hindi: 'ऊपरी दायाँ क्रॉप कोना',
      ),
      DocumentCorner.bottomRight => context.patramText(
        english: 'Bottom right crop corner',
        hindi: 'निचला दायाँ क्रॉप कोना',
      ),
      DocumentCorner.bottomLeft => context.patramText(
        english: 'Bottom left crop corner',
        hindi: 'निचला बायाँ क्रॉप कोना',
      ),
    };
    final moveLeft = CustomSemanticsAction(
      label: context.patramText(english: 'Move left', hindi: 'बाएँ ले जाएँ'),
    );
    final moveRight = CustomSemanticsAction(
      label: context.patramText(english: 'Move right', hindi: 'दाएँ ले जाएँ'),
    );
    final moveUp = CustomSemanticsAction(
      label: context.patramText(english: 'Move up', hindi: 'ऊपर ले जाएँ'),
    );
    final moveDown = CustomSemanticsAction(
      label: context.patramText(english: 'Move down', hindi: 'नीचे ले जाएँ'),
    );

    void nudge(double horizontalDirection, double verticalDirection) {
      onDelta(
        Offset(
          horizontalDirection * AppSpacing.xs,
          verticalDirection * AppSpacing.xs,
        ),
      );
    }

    return Semantics(
      container: true,
      focusable: true,
      label: label,
      value: context.patramText(
        english:
            '${(point.x * 100).round()} percent from left, '
            '${(point.y * 100).round()} percent from top',
        hindi:
            'बाएँ से ${(point.x * 100).round()} प्रतिशत, '
            'ऊपर से ${(point.y * 100).round()} प्रतिशत',
      ),
      customSemanticsActions: {
        moveLeft: () => nudge(-1, 0),
        moveRight: () => nudge(1, 0),
        moveUp: () => nudge(0, -1),
        moveDown: () => nudge(0, 1),
      },
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
              nudge(-1, 0),
          const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
              nudge(1, 0),
          const SingleActivator(LogicalKeyboardKey.arrowUp): () => nudge(0, -1),
          const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
              nudge(0, 1),
        },
        child: Focus(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onPanUpdate: (details) => onDelta(details.delta),
            child: SizedBox.square(
              dimension: AppSpacing.target,
              child: Center(
                child: Container(
                  width: AppSpacing.lg,
                  height: AppSpacing.lg,
                  decoration: BoxDecoration(
                    color: colors.secondary,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: colors.onSecondary,
                      width: AppSpacing.optical,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

final class _ManualCropPainter extends CustomPainter {
  const _ManualCropPainter({
    required this.imageRect,
    required this.corners,
    required this.lineColor,
    required this.scrimColor,
  });

  final Rect imageRect;
  final DocumentCorners corners;
  final Color lineColor;
  final Color scrimColor;

  @override
  void paint(Canvas canvas, Size size) {
    final points = corners.points
        .map(
          (point) => Offset(
            imageRect.left + (point.x * imageRect.width),
            imageRect.top + (point.y * imageRect.height),
          ),
        )
        .toList(growable: false);
    final documentPath = Path()..addPolygon(points, true);
    final outsidePath = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addPath(documentPath, Offset.zero);
    canvas.drawPath(outsidePath, Paint()..color = scrimColor);
    canvas.drawPath(
      documentPath,
      Paint()
        ..color = lineColor
        ..strokeWidth = AppSpacing.optical
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_ManualCropPainter oldDelegate) {
    return oldDelegate.imageRect != imageRect ||
        oldDelegate.corners != corners ||
        oldDelegate.lineColor != lineColor ||
        oldDelegate.scrimColor != scrimColor;
  }
}
