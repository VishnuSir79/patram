import 'package:flutter/material.dart';
import 'package:patram/app/theme/radius.dart';
import 'package:patram/app/theme/spacing.dart';
import 'package:patram/core/localization/patram_localizations.dart';
import 'package:patram/core/widgets/section_header.dart';
import 'package:patram/features/pdf/domain/entities/pdf_export.dart';

/// Responsive Material 3 controls for supported PDF settings.
class PdfExportOptions extends StatelessWidget {
  /// Creates PDF export controls.
  const PdfExportOptions({
    required this.configuration,
    required this.searchableAvailable,
    required this.premiumEnabled,
    required this.onChanged,
    this.onUpgrade,
    super.key,
  });

  /// Current settings.
  final PdfExportConfiguration configuration;

  /// Whether reviewed text exists for every page.
  final bool searchableAvailable;

  /// Whether compression controls are unlocked.
  final bool premiumEnabled;

  /// Reports one complete updated configuration.
  final ValueChanged<PdfExportConfiguration> onChanged;

  /// Opens the Premium upgrade flow.
  final VoidCallback? onUpgrade;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: context.patramText(
            english: 'PDF Format',
            hindi: 'PDF प्रारूप',
          ),
          supportingText: context.patramText(
            english: 'Choose how the approved pages will be composed.',
            hindi: 'स्वीकृत पृष्ठों को कैसे संयोजित करना है, चुनें।',
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        _OptionSurface(
          children: [
            DropdownButtonFormField<PdfPaperSize>(
              initialValue: configuration.paperSize,
              decoration: InputDecoration(
                labelText: context.patramText(
                  english: 'Page size',
                  hindi: 'पृष्ठ आकार',
                ),
                prefixIcon: const Icon(Icons.description_outlined),
              ),
              items: [
                const DropdownMenuItem(
                  value: PdfPaperSize.a4,
                  child: Text('A4'),
                ),
                DropdownMenuItem(
                  value: PdfPaperSize.letter,
                  child: Text(
                    context.patramText(english: 'Letter', hindi: 'लेटर'),
                  ),
                ),
              ],
              onChanged: (value) {
                if (value != null) {
                  onChanged(configuration.copyWith(paperSize: value));
                }
              },
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              context.patramText(
                english: 'Page margins',
                hindi: 'पृष्ठ मार्जिन',
              ),
              style: theme.textTheme.titleSmall,
            ),
            const SizedBox(height: AppSpacing.xs),
            Semantics(
              label: context.patramText(
                english:
                    'Page margins ${configuration.marginMillimeters.round()} millimetres',
                hindi:
                    'पृष्ठ मार्जिन ${configuration.marginMillimeters.round()} मिलीमीटर',
              ),
              slider: true,
              child: Slider(
                value: configuration.marginMillimeters,
                min: 0,
                max: 30,
                divisions: 6,
                label: '${configuration.marginMillimeters.round()} mm',
                onChanged: (value) {
                  onChanged(configuration.copyWith(marginMillimeters: value));
                },
              ),
            ),
            Text(
              context.patramText(
                english:
                    '${configuration.marginMillimeters.round()} mm on every side',
                hindi: 'हर ओर ${configuration.marginMillimeters.round()} मिमी',
              ),
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.lg),
            DropdownButtonFormField<PdfCompressionPreset>(
              initialValue: configuration.compression,
              decoration: InputDecoration(
                labelText: context.patramText(
                  english: 'Compression',
                  hindi: 'संपीड़न',
                ),
                prefixIcon: const Icon(Icons.compress_rounded),
              ),
              items: [
                DropdownMenuItem(
                  value: PdfCompressionPreset.low,
                  child: Text(
                    context.patramText(
                      english: 'Low — highest quality',
                      hindi: 'कम — सर्वोच्च गुणवत्ता',
                    ),
                  ),
                ),
                DropdownMenuItem(
                  value: PdfCompressionPreset.medium,
                  child: Text(
                    context.patramText(
                      english: 'Medium — balanced',
                      hindi: 'मध्यम — संतुलित',
                    ),
                  ),
                ),
                DropdownMenuItem(
                  value: PdfCompressionPreset.high,
                  child: Text(
                    context.patramText(
                      english: 'High — smallest file',
                      hindi: 'अधिक — सबसे छोटी फ़ाइल',
                    ),
                  ),
                ),
              ],
              onChanged: premiumEnabled
                  ? (value) {
                      if (value != null) {
                        onChanged(configuration.copyWith(compression: value));
                      }
                    }
                  : null,
            ),
            if (!premiumEnabled) ...[
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      context.patramText(
                        english:
                            'Free exports use balanced compression and include the Patram watermark.',
                        hindi:
                            'मुफ़्त निर्यात संतुलित संपीड़न का उपयोग करते हैं और पत्रम् वॉटरमार्क शामिल करते हैं।',
                      ),
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                  if (onUpgrade != null)
                    TextButton(
                      onPressed: onUpgrade,
                      child: Text(
                        context.patramText(
                          english: 'Upgrade',
                          hindi: 'अपग्रेड',
                        ),
                      ),
                    ),
                ],
              ),
            ],
            if (premiumEnabled) ...[
              const SizedBox(height: AppSpacing.lg),
              TextFormField(
                key: ValueKey(configuration.customWatermark),
                initialValue: configuration.customWatermark,
                maxLength: 80,
                decoration: InputDecoration(
                  labelText: context.patramText(
                    english: 'Custom watermark',
                    hindi: 'अपना वॉटरमार्क',
                  ),
                  helperText: context.patramText(
                    english: 'Leave blank to export without a watermark.',
                    hindi: 'वॉटरमार्क हटाने के लिए इसे खाली छोड़ें।',
                  ),
                  prefixIcon: const Icon(Icons.branding_watermark_outlined),
                ),
                onChanged: (value) {
                  onChanged(
                    configuration.copyWith(
                      customWatermark: value.trim(),
                      clearCustomWatermark: value.trim().isEmpty,
                    ),
                  );
                },
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            DropdownButtonFormField<PdfContentMode>(
              initialValue: configuration.contentMode,
              decoration: InputDecoration(
                labelText: context.patramText(
                  english: 'PDF content',
                  hindi: 'PDF सामग्री',
                ),
                prefixIcon: const Icon(Icons.text_snippet_outlined),
              ),
              items: [
                DropdownMenuItem(
                  value: PdfContentMode.imageOnly,
                  child: Text(
                    context.patramText(english: 'Image PDF', hindi: 'छवि PDF'),
                  ),
                ),
                DropdownMenuItem(
                  value: PdfContentMode.searchable,
                  enabled: searchableAvailable,
                  child: Text(
                    context.patramText(
                      english: 'Searchable PDF',
                      hindi: 'खोजने योग्य PDF',
                    ),
                  ),
                ),
              ],
              onChanged: (value) {
                if (value != null) {
                  onChanged(configuration.copyWith(contentMode: value));
                }
              },
            ),
            if (!searchableAvailable) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                context.patramText(
                  english:
                      'Searchable PDF requires reviewed text for every page. Image PDF remains available.',
                  hindi:
                      'खोजने योग्य PDF के लिए हर पृष्ठ का समीक्षित टेक्स्ट चाहिए। छवि PDF उपलब्ध है।',
                ),
                style: theme.textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class _OptionSurface extends StatelessWidget {
  const _OptionSurface({required this.children});

  final List<Widget> children;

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
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    );
  }
}
