import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:patram/app/theme/spacing.dart';
import 'package:patram/features/scanner/domain/entities/document_detection.dart';
import 'package:patram/features/scanner/domain/entities/scanner_controls.dart';
import 'package:patram/features/scanner/presentation/widgets/document_detection_overlay.dart';

/// Camera preview surface with gesture-to-intent translation only.
class ScannerPreviewSurface extends StatelessWidget {
  /// Creates the preview and optional camera gesture callbacks.
  const ScannerPreviewSurface({
    required this.controller,
    this.detection,
    this.focusPoint,
    this.onFocus,
    this.onZoomStart,
    this.onZoomUpdate,
    this.onZoomEnd,
    super.key,
  });

  /// Initialized plugin controller used only to render the preview texture.
  final CameraController controller;

  /// Latest stabilized live document proposal.
  final DocumentDetection? detection;

  /// Most recent normalized focus point.
  final ScannerFocusPoint? focusPoint;

  /// Called with normalized preview coordinates after a user tap.
  final ValueChanged<ScannerFocusPoint>? onFocus;

  /// Called at the beginning of a pinch gesture.
  final VoidCallback? onZoomStart;

  /// Called with the current pinch scale.
  final ValueChanged<double>? onZoomUpdate;

  /// Called when the pinch gesture ends.
  final VoidCallback? onZoomEnd;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return LayoutBuilder(
      builder: (context, constraints) {
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: onFocus == null
              ? null
              : (details) {
                  final x = (details.localPosition.dx / constraints.maxWidth)
                      .clamp(0.0, 1.0);
                  final y = (details.localPosition.dy / constraints.maxHeight)
                      .clamp(0.0, 1.0);
                  onFocus!(ScannerFocusPoint(x: x, y: y));
                },
          onScaleStart: onZoomStart == null ? null : (_) => onZoomStart!(),
          onScaleUpdate: onZoomUpdate == null
              ? null
              : (details) {
                  if (details.pointerCount > 1) {
                    onZoomUpdate!(details.scale);
                  }
                },
          onScaleEnd: onZoomEnd == null ? null : (_) => onZoomEnd!(),
          child: Stack(
            fit: StackFit.expand,
            children: [
              ColoredBox(color: colors.scrim),
              _CoveringCameraPreview(controller: controller),
              const ScannerFrameOverlay(),
              if (detection?.corners case final corners?)
                AnimatedDocumentGuide(
                  corners: corners,
                  sourceAspectRatio: _orientedPreviewAspectRatio(controller),
                ),
              if (focusPoint case final point?)
                Positioned(
                  left:
                      (constraints.maxWidth * point.x) -
                      (AppSpacing.target / 2),
                  top:
                      (constraints.maxHeight * point.y) -
                      (AppSpacing.target / 2),
                  child: IgnorePointer(
                    child: Container(
                      width: AppSpacing.target,
                      height: AppSpacing.target,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: colors.onPrimary,
                          width: AppSpacing.optical,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  double _orientedPreviewAspectRatio(CameraController controller) {
    final previewSize = controller.value.previewSize;
    if (previewSize == null || previewSize.width == 0) {
      return 3 / 4;
    }
    return previewSize.height / previewSize.width;
  }
}

class _CoveringCameraPreview extends StatelessWidget {
  const _CoveringCameraPreview({required this.controller});

  final CameraController controller;

  @override
  Widget build(BuildContext context) {
    final previewSize = controller.value.previewSize;
    if (previewSize == null) {
      return const SizedBox.shrink();
    }

    return ClipRect(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: previewSize.height,
          height: previewSize.width,
          child: CameraPreview(controller),
        ),
      ),
    );
  }
}

/// Static page-positioning guide that makes no detection claim.
class ScannerFrameOverlay extends StatelessWidget {
  /// Creates the camera guide.
  const ScannerFrameOverlay({super.key});

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: CustomPaint(
        painter: _ScannerFramePainter(
          color: Theme.of(context).colorScheme.onPrimary,
        ),
      ),
    );
  }
}

class _ScannerFramePainter extends CustomPainter {
  const _ScannerFramePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final frame = Rect.fromLTRB(
      AppSpacing.xxl,
      AppSpacing.hero,
      size.width - AppSpacing.xxl,
      size.height - (AppSpacing.hero + AppSpacing.xxl),
    );
    final paint = Paint()
      ..color = color
      ..strokeWidth = AppSpacing.optical
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.square;
    final corner = AppSpacing.xxl;

    canvas
      ..drawLine(frame.topLeft, frame.topLeft + Offset(corner, 0), paint)
      ..drawLine(frame.topLeft, frame.topLeft + Offset(0, corner), paint)
      ..drawLine(frame.topRight, frame.topRight - Offset(corner, 0), paint)
      ..drawLine(frame.topRight, frame.topRight + Offset(0, corner), paint)
      ..drawLine(frame.bottomLeft, frame.bottomLeft + Offset(corner, 0), paint)
      ..drawLine(frame.bottomLeft, frame.bottomLeft - Offset(0, corner), paint)
      ..drawLine(
        frame.bottomRight,
        frame.bottomRight - Offset(corner, 0),
        paint,
      )
      ..drawLine(
        frame.bottomRight,
        frame.bottomRight - Offset(0, corner),
        paint,
      );
  }

  @override
  bool shouldRepaint(_ScannerFramePainter oldDelegate) {
    return oldDelegate.color != color;
  }
}
