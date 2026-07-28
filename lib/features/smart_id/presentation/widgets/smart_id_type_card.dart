import 'package:flutter/material.dart';
import 'package:patram/app/theme/radius.dart';
import 'package:patram/app/theme/spacing.dart';
import 'package:patram/core/localization/patram_localizations.dart';
import 'package:patram/features/smart_id/domain/entities/smart_id_document.dart';

/// Accessible Material 3 selection card for one supported ID policy.
class SmartIdTypeCard extends StatelessWidget {
  /// Creates the card.
  const SmartIdTypeCard({
    required this.specification,
    required this.onSelected,
    super.key,
  });

  /// ID policy represented by this card.
  final SmartIdSpecification specification;

  /// Handles explicit user selection.
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final sideDescription = specification.supportsBack
        ? context.patramText(
            english: 'Front with optional back',
            hindi: 'सामने और वैकल्पिक पीछे का भाग',
          )
        : context.patramText(english: 'Single side', hindi: 'एक तरफ़');
    return Semantics(
      button: true,
      label: '${specification.label}. $sideDescription',
      onTap: onSelected,
      child: ExcludeSemantics(
        child: Material(
          color: colors.surfaceContainerLow,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.panel),
            side: BorderSide(color: colors.outlineVariant),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onSelected,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: AppSpacing.hero),
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Row(
                  children: [
                    Container(
                      width: AppSpacing.target,
                      height: AppSpacing.target,
                      decoration: BoxDecoration(
                        color: colors.primaryContainer,
                        borderRadius: BorderRadius.circular(AppRadius.control),
                      ),
                      child: Icon(
                        _iconFor(specification.type),
                        color: colors.onPrimaryContainer,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            specification.label,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: AppSpacing.xxs),
                          Text(
                            sideDescription,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

IconData _iconFor(SmartIdType type) {
  return switch (type) {
    SmartIdType.passport => Icons.menu_book_outlined,
    SmartIdType.vehicleRc => Icons.directions_car_outlined,
    SmartIdType.drivingLicence => Icons.badge_outlined,
    _ => Icons.credit_card_outlined,
  };
}
