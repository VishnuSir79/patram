import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:patram/app/theme/radius.dart';
import 'package:patram/app/theme/spacing.dart';
import 'package:patram/features/developer_scanner_lab/domain/entities/developer_scanner_lab_models.dart';
import 'package:patram/features/developer_scanner_lab/presentation/providers/developer_scanner_lab_state.dart';
import 'package:patram/features/scanner/domain/entities/document_geometry.dart';

final class DeveloperGeometryViewport extends StatelessWidget {
  const DeveloperGeometryViewport({
    required this.state,
    required this.onOpenImage,
    super.key,
  });

  final DeveloperScannerLabState state;
  final ValueChanged<Uint8List> onOpenImage;

  @override
  Widget build(BuildContext context) {
    final source = state.source;
    if (source == null) return const SizedBox.shrink();
    return Semantics(
      label: 'Document geometry preview',
      button: true,
      child: InkWell(
        onTap: () => onOpenImage(source.previewBytes),
        borderRadius: BorderRadius.circular(AppRadius.panel),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.panel),
          child: ColoredBox(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            child: AspectRatio(
              aspectRatio: source.width / source.height,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.memory(source.previewBytes, fit: BoxFit.contain),
                  if (state.showMask)
                    if (state.maskBytes case final bytes?)
                      Image.memory(bytes, fit: BoxFit.contain),
                  if (state.showEdges)
                    if (state.edgeBytes case final bytes?)
                      Image.memory(bytes, fit: BoxFit.contain),
                  CustomPaint(
                    painter: DeveloperCornerPainter(
                      corners: state.corners,
                      color: Theme.of(context).colorScheme.primary,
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

final class DeveloperCornerPainter extends CustomPainter {
  const DeveloperCornerPainter({required this.corners, required this.color});

  final DocumentCorners? corners;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final points = corners?.points;
    if (points == null) return;
    final offsets = points
        .map((point) => Offset(point.x * size.width, point.y * size.height))
        .toList(growable: false);
    final path = Path()..moveTo(offsets.first.dx, offsets.first.dy);
    for (final point in offsets.skip(1)) {
      path.lineTo(point.dx, point.dy);
    }
    path.close();
    final linePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = AppSpacing.optical;
    final cornerPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    canvas.drawPath(path, linePaint);
    for (final point in offsets) {
      canvas.drawCircle(point, AppSpacing.xxs, cornerPaint);
    }
  }

  @override
  bool shouldRepaint(DeveloperCornerPainter oldDelegate) {
    return oldDelegate.corners != corners || oldDelegate.color != color;
  }
}

final class DeveloperFilterGrid extends StatelessWidget {
  const DeveloperFilterGrid({
    required this.previews,
    required this.times,
    required this.onSelected,
    required this.onOpenImage,
    super.key,
  });

  final Map<DeveloperLabFilter, Uint8List> previews;
  final Map<DeveloperLabFilter, double> times;
  final ValueChanged<DeveloperLabFilter> onSelected;
  final ValueChanged<Uint8List> onOpenImage;

  @override
  Widget build(BuildContext context) {
    final filters = DeveloperLabFilter.values
        .where((filter) => filter != DeveloperLabFilter.original)
        .toList(growable: false);
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: AppSpacing.sm,
        mainAxisSpacing: AppSpacing.sm,
        childAspectRatio: 0.76,
      ),
      itemCount: filters.length,
      itemBuilder: (context, index) {
        final filter = filters[index];
        final bytes = previews[filter];
        return Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: bytes == null
                ? null
                : () {
                    onSelected(filter);
                    onOpenImage(bytes);
                  },
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: bytes == null
                      ? const Center(child: CircularProgressIndicator())
                      : ColoredBox(
                          color: Theme.of(
                            context,
                          ).colorScheme.surfaceContainerLowest,
                          child: Image.memory(bytes, fit: BoxFit.contain),
                        ),
                ),
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          filter.label,
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                      ),
                      if (times[filter] case final time?)
                        Text('${time.toStringAsFixed(0)} ms'),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

final class DeveloperBeforeAfter extends StatefulWidget {
  const DeveloperBeforeAfter({
    required this.before,
    required this.after,
    required this.afterLabel,
    required this.aspectRatio,
    super.key,
  });

  final Uint8List before;
  final Uint8List after;
  final String afterLabel;
  final double aspectRatio;

  @override
  State<DeveloperBeforeAfter> createState() => _DeveloperBeforeAfterState();
}

final class _DeveloperBeforeAfterState extends State<DeveloperBeforeAfter> {
  double _position = 0.5;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.panel),
          child: AspectRatio(
            aspectRatio: widget.aspectRatio,
            child: LayoutBuilder(
              builder: (context, constraints) {
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.memory(widget.before, fit: BoxFit.contain),
                    ClipRect(
                      clipper: _HorizontalRevealClipper(_position),
                      child: Image.memory(widget.after, fit: BoxFit.contain),
                    ),
                    Positioned(
                      left:
                          (constraints.maxWidth * _position) -
                          AppSpacing.optical,
                      top: 0,
                      bottom: 0,
                      child: ColoredBox(
                        color: Theme.of(context).colorScheme.primary,
                        child: const SizedBox(width: AppSpacing.optical),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
        Slider(
          value: _position,
          label: '${(_position * 100).round()}% ${widget.afterLabel}',
          onChanged: (value) => setState(() => _position = value),
        ),
      ],
    );
  }
}

final class DeveloperControlSlider extends StatelessWidget {
  const DeveloperControlSlider({
    required this.label,
    required this.value,
    required this.minimum,
    required this.maximum,
    required this.onChanged,
    super.key,
  });

  final String label;
  final double value;
  final double minimum;
  final double maximum;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      value: value.toStringAsFixed(2),
      slider: true,
      child: Row(
        children: [
          SizedBox(
            width: 128,
            child: Text(label, style: Theme.of(context).textTheme.bodyMedium),
          ),
          Expanded(
            child: Slider(
              value: value,
              min: minimum,
              max: maximum,
              label: value.toStringAsFixed(2),
              onChanged: onChanged,
            ),
          ),
          SizedBox(
            width: AppSpacing.target,
            child: Text(value.toStringAsFixed(2)),
          ),
        ],
      ),
    );
  }
}

final class DeveloperDiagnosticsGrid extends StatelessWidget {
  const DeveloperDiagnosticsGrid({required this.state, super.key});

  final DeveloperScannerLabState state;

  @override
  Widget build(BuildContext context) {
    final source = state.source;
    final entries = <(String, String)>[
      (
        'Resolution',
        source == null ? '—' : '${source.width} × ${source.height}',
      ),
      ('Confidence', '${(state.confidence * 100).toStringAsFixed(1)}%'),
      ('Paper Confidence', _percentage(state.confidences.paperConfidence)),
      (
        'Geometry Confidence',
        _percentage(state.confidences.geometryConfidence),
      ),
      ('Corner Confidence', _percentage(state.confidences.cornerConfidence)),
      (
        'Perspective Confidence',
        _percentage(state.confidences.perspectiveConfidence),
      ),
      ('Edge Confidence', _percentage(state.confidences.edgeConfidence)),
      ('Measurement scope', state.confidences.subject),
      (
        'Geometry failure reasons',
        state.detectionTimeMs == null
            ? '—'
            : state.confidences.failureReasons.isEmpty
            ? 'None'
            : state.confidences.failureReasons.join('\n'),
      ),
      ('Detection', _milliseconds(state.detectionTimeMs)),
      ('Perspective', _degrees(state.perspectiveAngle)),
      ('Skew', _degrees(state.skewAngle)),
      (
        'Crop ratio',
        state.cropRatio == null
            ? '—'
            : '${(state.cropRatio! * 100).toStringAsFixed(1)}%',
      ),
      ('OCR', _milliseconds(state.ocrTimeMs)),
      (
        'OCR confidence',
        state.ocrConfidence == null
            ? 'Unavailable'
            : '${(state.ocrConfidence! * 100).toStringAsFixed(1)}%',
      ),
    ];
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: entries
          .map((entry) {
            return SizedBox(
              width: 164,
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.$1,
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                      const SizedBox(height: AppSpacing.xxs),
                      Text(
                        entry.$2,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ],
                  ),
                ),
              ),
            );
          })
          .toList(growable: false),
    );
  }

  String _milliseconds(double? value) {
    return value == null ? '—' : '${value.toStringAsFixed(0)} ms';
  }

  String _percentage(double value) =>
      state.detectionTimeMs == null ? '—' : '${value.toStringAsFixed(1)}%';

  String _degrees(double? value) {
    return value == null ? '—' : '${value.toStringAsFixed(2)}°';
  }
}

final class _HorizontalRevealClipper extends CustomClipper<Rect> {
  const _HorizontalRevealClipper(this.position);

  final double position;

  @override
  Rect getClip(Size size) =>
      Rect.fromLTWH(0, 0, size.width * position, size.height);

  @override
  bool shouldReclip(_HorizontalRevealClipper oldClipper) {
    return oldClipper.position != position;
  }
}
