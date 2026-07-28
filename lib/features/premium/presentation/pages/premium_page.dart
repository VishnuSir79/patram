import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:patram/app/theme/radius.dart';
import 'package:patram/app/theme/spacing.dart';
import 'package:patram/core/localization/patram_localizations.dart';
import 'package:patram/core/widgets/loading_view.dart';
import 'package:patram/core/widgets/patram_app_bar.dart';
import 'package:patram/core/widgets/patram_scaffold.dart';
import 'package:patram/core/widgets/primary_button.dart';
import 'package:patram/core/widgets/secondary_button.dart';
import 'package:patram/features/premium/domain/entities/premium_entitlement.dart';
import 'package:patram/features/premium/presentation/providers/premium_provider.dart';
import 'package:patram/features/premium/presentation/providers/premium_state.dart';
import 'package:url_launcher/url_launcher.dart';

final class PremiumPage extends ConsumerWidget {
  const PremiumPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(premiumControllerProvider);
    final controller = ref.read(premiumControllerProvider.notifier);
    if (state.status == PremiumStatus.loading) {
      return PatramScaffold(
        appBar: PatramAppBar(
          title: context.patramText(
            english: 'Patram Premium',
            hindi: 'पत्रम् प्रीमियम',
          ),
        ),
        body: LoadingView(
          message: context.patramText(
            english: 'Connecting to Google Play…',
            hindi: 'Google Play से कनेक्ट हो रहा है…',
          ),
        ),
      );
    }
    return PatramScaffold(
      appBar: PatramAppBar(
        title: context.patramText(
          english: 'Patram Premium',
          hindi: 'पत्रम् प्रीमियम',
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
        children: [
          _PremiumHeader(state: state),
          const SizedBox(height: AppSpacing.xl),
          for (final feature in _features(context))
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.check_circle_outline_rounded),
              title: Text(feature),
            ),
          const SizedBox(height: AppSpacing.lg),
          if (state.entitlement.isPremium)
            PrimaryButton(
              label: context.patramText(
                english: 'Manage Subscription',
                hindi: 'सदस्यता प्रबंधित करें',
              ),
              icon: Icons.open_in_new_rounded,
              onPressed: () => unawaited(_openSubscriptionManagement()),
            )
          else ...[
            PrimaryButton(
              label: state.product == null
                  ? context.patramText(
                      english: 'Premium Unavailable',
                      hindi: 'प्रीमियम उपलब्ध नहीं है',
                    )
                  : context.patramText(
                      english: 'Upgrade — ${state.product!.localizedPrice}',
                      hindi: 'अपग्रेड करें — ${state.product!.localizedPrice}',
                    ),
              icon: Icons.workspace_premium_outlined,
              isLoading: state.status == PremiumStatus.purchasing,
              loadingSemanticLabel: context.patramText(
                english: 'Waiting for Google Play',
                hindi: 'Google Play की प्रतीक्षा हो रही है',
              ),
              onPressed: state.product == null || state.isBusy
                  ? null
                  : controller.purchase,
            ),
            const SizedBox(height: AppSpacing.sm),
            SecondaryButton(
              label: context.patramText(
                english: 'Restore Purchase',
                hindi: 'खरीद पुनर्स्थापित करें',
              ),
              icon: Icons.restore_rounded,
              onPressed: state.isBusy ? null : controller.restore,
            ),
          ],
          if (state.failureCode != null ||
              state.status == PremiumStatus.unavailable) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              context.patramText(
                english:
                    'Google Play billing is not available for this install. Purchases require a Play-distributed test or production build with the Premium subscription configured.',
                hindi:
                    'इस इंस्टॉल के लिए Google Play बिलिंग उपलब्ध नहीं है। खरीद के लिए Premium सदस्यता कॉन्फ़िगर किया हुआ Play-वितरित परीक्षण या प्रोडक्शन बिल्ड आवश्यक है।',
              ),
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
            const SizedBox(height: AppSpacing.sm),
            SecondaryButton(
              label: context.patramText(
                english: 'Try Again',
                hindi: 'फिर प्रयास करें',
              ),
              expand: false,
              onPressed: controller.retry,
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          Text(
            context.patramText(
              english:
                  'Price and billing period are shown by Google Play before purchase. The subscription renews automatically until cancelled in Google Play. Free includes scanning up to 25 pages per document, PDF and image export, rotate, reorder, the document Library, and the stated OCR and Smart ID trials.',
              hindi:
                  'खरीद से पहले कीमत और बिलिंग अवधि Google Play दिखाता है। Google Play में रद्द किए जाने तक सदस्यता अपने आप नवीनीकृत होती है। मुफ़्त योजना में प्रति दस्तावेज़ 25 पृष्ठ तक स्कैनिंग, PDF और छवि निर्यात, घुमाना, क्रम बदलना, दस्तावेज़ लाइब्रेरी और बताए गए OCR तथा Smart ID ट्रायल शामिल हैं।',
            ),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

final class _PremiumHeader extends StatelessWidget {
  const _PremiumHeader({required this.state});

  final PremiumState state;

  @override
  Widget build(BuildContext context) {
    final premium = state.entitlement.isPremium;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(AppRadius.panel),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          children: [
            Icon(
              premium
                  ? Icons.verified_rounded
                  : Icons.workspace_premium_outlined,
              size: 48,
              color: Theme.of(context).colorScheme.onPrimaryContainer,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              premium
                  ? context.patramText(
                      english: 'Premium active',
                      hindi: 'प्रीमियम सक्रिय है',
                    )
                  : context.patramText(
                      english: 'Do more without compromising control',
                      hindi: 'नियंत्रण से समझौता किए बिना अधिक करें',
                    ),
              style: Theme.of(context).textTheme.headlineSmall,
              textAlign: TextAlign.center,
            ),
            if (!premium) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                context.patramText(
                  english:
                      '${PremiumEntitlement.trialLimit} OCR sessions and ${PremiumEntitlement.trialLimit} Smart ID generations are included in the free trial.',
                  hindi:
                      'मुफ़्त ट्रायल में ${PremiumEntitlement.trialLimit} OCR सत्र और ${PremiumEntitlement.trialLimit} Smart ID जनरेशन शामिल हैं।',
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

List<String> _features(BuildContext context) {
  return [
    context.patramText(
      english: 'Unlimited pages per document',
      hindi: 'प्रति दस्तावेज़ असीमित पृष्ठ',
    ),
    context.patramText(
      english: 'Unlimited OCR sessions',
      hindi: 'असीमित OCR सत्र',
    ),
    context.patramText(
      english: 'Unlimited Smart ID generations',
      hindi: 'असीमित Smart ID जनरेशन',
    ),
    context.patramText(
      english: 'Remove or customize the PDF watermark',
      hindi: 'PDF वॉटरमार्क हटाएँ या बदलें',
    ),
    context.patramText(
      english: 'PDF compression controls',
      hindi: 'PDF कम्प्रेशन नियंत्रण',
    ),
    context.patramText(
      english: 'Insert, delete, and replace pages',
      hindi: 'पृष्ठ जोड़ें, हटाएँ और बदलें',
    ),
    context.patramText(english: 'Merge PDF files', hindi: 'PDF फ़ाइलें जोड़ें'),
    context.patramText(
      english: 'Encrypted backup and restore',
      hindi: 'एन्क्रिप्टेड बैकअप और पुनर्स्थापना',
    ),
  ];
}

Future<void> _openSubscriptionManagement() {
  return launchUrl(
    Uri.parse(
      'https://play.google.com/store/account/subscriptions'
      '?sku=${PremiumProducts.monthlySubscriptionId}'
      '&package=in.patram.app',
    ),
    mode: LaunchMode.externalApplication,
  );
}
