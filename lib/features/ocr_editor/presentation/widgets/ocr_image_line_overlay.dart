import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:patram/app/theme/radius.dart';
import 'package:patram/app/theme/spacing.dart';
import 'package:patram/core/localization/patram_localizations.dart';
import 'package:patram/features/document_session/domain/repositories/session_image_repository.dart';
import 'package:patram/features/document_session/presentation/widgets/session_image_view.dart';
import 'package:patram/features/ocr/domain/entities/ocr_document.dart';
import 'package:patram/features/ocr_editor/domain/entities/ocr_editable_document.dart';

/// Page preview with tappable, confidence-aware OCR line regions.
class OcrImageLineOverlay extends StatelessWidget {
  const OcrImageLineOverlay({
    required this.page,
    required this.selection,
    required this.onLineSelected,
    super.key,
  });

  final OcrEditablePage page;
  final OcrLineSelection? selection;
  final ValueChanged<int> onLineSelected;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.panel),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.panel),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final viewport = Size(constraints.maxWidth, constraints.maxHeight);
            final rotated = page.rotationQuarterTurns.isOdd;
            final source = Size(
              rotated
                  ? page.image.height.toDouble()
                  : page.image.width.toDouble(),
              rotated
                  ? page.image.width.toDouble()
                  : page.image.height.toDouble(),
            );
            final fitted = applyBoxFit(BoxFit.contain, source, viewport);
            final imageRect = Alignment.center.inscribe(
              fitted.destination,
              Offset.zero & viewport,
            );
            return Stack(
              fit: StackFit.expand,
              children: [
                SessionImageView(
                  image: page.image,
                  variant: SessionImageVariant.preview,
                  quarterTurns: page.rotationQuarterTurns,
                  semanticLabel: context.patramText(
                    english: 'Scanned image for page ${page.pageIndex + 1}',
                    hindi: 'पृष्ठ ${page.pageIndex + 1} की स्कैन की गई छवि',
                  ),
                ),
                for (final entry in page.lines.indexed)
                  if (entry.$2.boundingBox case final bounds?)
                    ..._lineLayers(
                      context,
                      imageRect,
                      entry.$1,
                      entry.$2,
                      bounds,
                    ),
              ],
            );
          },
        ),
      ),
    );
  }

  List<Widget> _lineLayers(
    BuildContext context,
    Rect imageRect,
    int index,
    OcrTextLine line,
    OcrBoundingBox bounds,
  ) {
    final colors = Theme.of(context).colorScheme;
    final exact = Rect.fromLTRB(
      imageRect.left + bounds.left * imageRect.width,
      imageRect.top + bounds.top * imageRect.height,
      imageRect.left + bounds.right * imageRect.width,
      imageRect.top + bounds.bottom * imageRect.height,
    );
    final selected =
        selection?.pageId == page.pageId && selection?.lineIndex == index;
    final color = _confidenceColor(colors, line.confidence);
    final hitWidth = math.max(exact.width, AppSpacing.target);
    final hitHeight = math.max(exact.height, AppSpacing.target);
    final hit = Rect.fromCenter(
      center: exact.center,
      width: hitWidth,
      height: hitHeight,
    ).intersect(imageRect);
    final confidence = line.confidence;
    final confidenceLabel = confidence == null
        ? context.patramText(
            english: 'confidence unavailable',
            hindi: 'विश्वास उपलब्ध नहीं है',
          )
        : context.patramText(
            english: '${(confidence * 100).round()} percent confidence',
            hindi: '${(confidence * 100).round()} प्रतिशत विश्वास',
          );
    return [
      Positioned.fromRect(
        rect: exact,
        child: IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: selected ? color.withValues(alpha: 0.18) : null,
              border: Border.all(
                color: color,
                width: selected ? AppSpacing.optical : 1,
              ),
              borderRadius: BorderRadius.circular(AppRadius.small),
            ),
          ),
        ),
      ),
      Positioned.fromRect(
        rect: hit,
        child: Semantics(
          button: true,
          selected: selected,
          label: '${line.text}, $confidenceLabel',
          onTap: () => onLineSelected(index),
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: () => onLineSelected(index),
          ),
        ),
      ),
    ];
  }
}

Color _confidenceColor(ColorScheme colors, double? confidence) {
  if (confidence == null) {
    return colors.outline;
  }
  if (confidence >= 0.85) {
    return colors.tertiary;
  }
  if (confidence >= 0.65) {
    return colors.secondary;
  }
  return colors.error;
}
