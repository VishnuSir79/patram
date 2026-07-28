import 'package:flutter/material.dart';
import 'package:patram/app/theme/spacing.dart';
import 'package:patram/core/localization/patram_localizations.dart';
import 'package:patram/core/widgets/patram_app_bar.dart';
import 'package:patram/core/widgets/patram_scaffold.dart';
import 'package:patram/core/widgets/section_header.dart';
import 'package:patram/features/smart_id/domain/entities/smart_id_document.dart';
import 'package:patram/features/smart_id/presentation/widgets/smart_id_type_card.dart';

/// First Smart ID step: an explicit, non-inferred ID type selection.
class SmartIdTypePage extends StatelessWidget {
  /// Creates the page.
  const SmartIdTypePage({required this.onSelected, super.key});

  /// Starts capture for the selected policy.
  final ValueChanged<SmartIdType> onSelected;

  @override
  Widget build(BuildContext context) {
    return PatramScaffold(
      appBar: PatramAppBar(
        title: context.patramText(english: 'Smart ID', hindi: 'स्मार्ट आईडी'),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: AppSpacing.xxl),
        children: [
          SectionHeader(
            title: context.patramText(
              english: 'Choose ID type',
              hindi: 'आईडी का प्रकार चुनें',
            ),
            supportingText: context.patramText(
              english:
                  'Patram uses your choice only to set the page ratio and side workflow. It does not identify the document automatically.',
              hindi:
                  'पत्रम् आपके चयन का उपयोग केवल पृष्ठ अनुपात और दोनों तरफ़ के कार्यप्रवाह के लिए करता है। यह दस्तावेज़ की पहचान अपने आप नहीं करता।',
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          for (final specification in SmartIdSpecification.specifications) ...[
            SmartIdTypeCard(
              specification: specification,
              onSelected: () => onSelected(specification.type),
            ),
            if (specification != SmartIdSpecification.specifications.last)
              const SizedBox(height: AppSpacing.sm),
          ],
        ],
      ),
    );
  }
}
