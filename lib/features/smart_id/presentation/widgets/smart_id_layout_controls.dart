import 'package:flutter/material.dart';
import 'package:patram/app/theme/radius.dart';
import 'package:patram/app/theme/spacing.dart';
import 'package:patram/core/localization/patram_localizations.dart';
import 'package:patram/features/smart_id/domain/entities/smart_id_document.dart';

/// User-controlled print orientation and A4 margin controls.
class SmartIdLayoutControls extends StatelessWidget {
  /// Creates layout controls.
  const SmartIdLayoutControls({
    required this.orientation,
    required this.marginMillimeters,
    required this.enabled,
    required this.onOrientationChanged,
    required this.onMarginChanged,
    super.key,
  });

  /// Selected card orientation.
  final SmartIdOrientation orientation;

  /// Minimum A4 margin.
  final double marginMillimeters;

  /// Whether settings accept input.
  final bool enabled;

  /// Reports orientation changes.
  final ValueChanged<SmartIdOrientation> onOrientationChanged;

  /// Reports margin changes.
  final ValueChanged<double> onMarginChanged;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.panel),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              context.patramText(english: 'A4 layout', hindi: 'A4 लेआउट'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.sm),
            SegmentedButton<SmartIdOrientation>(
              segments: [
                ButtonSegment(
                  value: SmartIdOrientation.landscape,
                  icon: const Icon(Icons.crop_landscape_rounded),
                  label: Text(
                    context.patramText(
                      english: 'Landscape',
                      hindi: 'लैंडस्केप',
                    ),
                  ),
                ),
                ButtonSegment(
                  value: SmartIdOrientation.portrait,
                  icon: const Icon(Icons.crop_portrait_rounded),
                  label: Text(
                    context.patramText(english: 'Portrait', hindi: 'पोर्ट्रेट'),
                  ),
                ),
              ],
              selected: {orientation},
              onSelectionChanged: enabled
                  ? (selection) => onOrientationChanged(selection.single)
                  : null,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              context.patramText(
                english: 'Page margin: ${marginMillimeters.round()} mm',
                hindi: 'पृष्ठ मार्जिन: ${marginMillimeters.round()} मिमी',
              ),
              style: Theme.of(context).textTheme.titleSmall,
            ),
            Semantics(
              slider: true,
              label: context.patramText(
                english:
                    'A4 page margin ${marginMillimeters.round()} millimetres',
                hindi: 'A4 पृष्ठ मार्जिन ${marginMillimeters.round()} मिलीमीटर',
              ),
              child: Slider(
                value: marginMillimeters,
                min: 0,
                max: 30,
                divisions: 6,
                label: context.patramText(
                  english: '${marginMillimeters.round()} mm',
                  hindi: '${marginMillimeters.round()} मिमी',
                ),
                onChanged: enabled ? onMarginChanged : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
