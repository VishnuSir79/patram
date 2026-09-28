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
import 'package:patram/core/widgets/section_header.dart';
import 'package:patram/features/premium/domain/entities/premium_entitlement.dart';
import 'package:patram/features/premium/presentation/providers/premium_provider.dart';
import 'package:patram/features/premium/presentation/providers/premium_state.dart';
import 'package:url_launcher/url_launcher.dart';

final class PremiumPage extends ConsumerWidget {
  const PremiumPage({this.onPrivacyPolicy, super.key});

  final VoidCallback? onPrivacyPolicy;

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
            english: 'Connecting securely to Google Play…',
            hindi: 'Google Play से सुरक्षित रूप से जुड़ रहे हैं…',
          ),
        ),
      );
    }

    final isPremium = state.entitlement.isPremium;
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
          if (!isPremium)
            _PlanCard(product: state.product)
          else
            _ActivePlanCard(entitlement: state.entitlement),
          const SizedBox(height: AppSpacing.xl),
          SectionHeader(
            title: context.patramText(
              english: 'Compare plans',
              hindi: 'योजनाओं की तुलना',
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          const _FeatureComparison(),
          const SizedBox(height: AppSpacing.xl),
          if (isPremium)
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
            _BillingNotice(onRetry: controller.retry),
          ],
          const SizedBox(height: AppSpacing.xl),
          _LegalLinks(onPrivacyPolicy: onPrivacyPolicy),
          const SizedBox(height: AppSpacing.md),
          Text(
            context.patramText(
              english:
                  'Google Play shows the final price and billing period before purchase. Subscriptions renew automatically until cancelled in Google Play.',
              hindi:
                  'खरीद से पहले Google Play अंतिम कीमत और बिलिंग अवधि दिखाता है। Google Play में रद्द किए जाने तक सदस्यता अपने आप नवीनीकृत होती है।',
            ),
            textAlign: TextAlign.center,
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
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      container: true,
      label: premium
          ? context.patramText(
              english: 'Patram Premium is active',
              hindi: 'पत्रम् प्रीमियम सक्रिय है',
            )
          : context.patramText(
              english: 'Patram Premium upgrade',
              hindi: 'पत्रम् प्रीमियम अपग्रेड',
            ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [colors.primaryContainer, colors.secondaryContainer],
          ),
          borderRadius: BorderRadius.circular(AppRadius.panel),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.surface.withValues(alpha: 0.72),
                  shape: BoxShape.circle,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Icon(
                    premium
                        ? Icons.verified_rounded
                        : Icons.workspace_premium_outlined,
                    size: AppSpacing.xxl,
                    color: colors.primary,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                premium
                    ? context.patramText(
                        english: 'Premium active',
                        hindi: 'प्रीमियम सक्रिय है',
                      )
                    : context.patramText(
                        english: 'More control for demanding documents',
                        hindi: 'महत्वपूर्ण दस्तावेज़ों के लिए अधिक नियंत्रण',
                      ),
                style: Theme.of(context).textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                premium
                    ? context.patramText(
                        english:
                            'Your verified Google Play entitlement is available on this device.',
                        hindi:
                            'आपकी सत्यापित Google Play सदस्यता इस डिवाइस पर उपलब्ध है।',
                      )
                    : context.patramText(
                        english:
                            'Keep the same private, on-device workflow while removing document and trial limits.',
                        hindi:
                            'उसी निजी, ऑन-डिवाइस प्रक्रिया के साथ दस्तावेज़ और ट्रायल सीमाएँ हटाएँ।',
                      ),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

final class _PlanCard extends StatelessWidget {
  const _PlanCard({required this.product});

  final PremiumProduct? product;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      container: true,
      label: context.patramText(
        english: product == null
            ? 'Premium plan details are unavailable'
            : 'Premium plan, ${product!.localizedPrice}, billed by Google Play',
        hindi: product == null
            ? 'प्रीमियम योजना की जानकारी उपलब्ध नहीं है'
            : 'प्रीमियम योजना, ${product!.localizedPrice}, Google Play द्वारा बिल किया जाएगा',
      ),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      context.patramText(
                        english: 'Premium subscription',
                        hindi: 'प्रीमियम सदस्यता',
                      ),
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  Chip(
                    avatar: const Icon(
                      Icons.security_rounded,
                      size: AppSpacing.lg,
                    ),
                    label: const Text('Google Play'),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                product?.localizedPrice ??
                    context.patramText(
                      english: 'Price unavailable',
                      hindi: 'कीमत उपलब्ध नहीं है',
                    ),
                style: Theme.of(
                  context,
                ).textTheme.headlineMedium?.copyWith(color: colors.primary),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                product?.description ??
                    context.patramText(
                      english:
                          'Open this page from a Google Play test or production install to load the configured plan.',
                      hindi:
                          'कॉन्फ़िगर की गई योजना देखने के लिए Google Play टेस्ट या प्रोडक्शन इंस्टॉल से यह पृष्ठ खोलें।',
                    ),
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

final class _ActivePlanCard extends StatelessWidget {
  const _ActivePlanCard({required this.entitlement});

  final PremiumEntitlement entitlement;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.all(AppSpacing.md),
        leading: const Icon(Icons.verified_user_outlined),
        title: Text(
          context.patramText(
            english: 'Verified by Patram and Google Play',
            hindi: 'पत्रम् और Google Play द्वारा सत्यापित',
          ),
        ),
        subtitle: Text(
          context.patramText(
            english:
                'Subscription status: ${entitlement.subscriptionState.name}',
            hindi: 'सदस्यता स्थिति: ${entitlement.subscriptionState.name}',
          ),
        ),
      ),
    );
  }
}

final class _FeatureComparison extends StatelessWidget {
  const _FeatureComparison();

  @override
  Widget build(BuildContext context) {
    final rows = <({String feature, String free, String premium})>[
      (
        feature: context.patramText(english: 'Documents', hindi: 'दस्तावेज़'),
        free: context.patramText(
          english: 'Unlimited, 25 pages each',
          hindi: 'असीमित, प्रत्येक में 25 पृष्ठ',
        ),
        premium: context.patramText(
          english: 'Unlimited pages',
          hindi: 'असीमित पृष्ठ',
        ),
      ),
      (
        feature: 'OCR',
        free: context.patramText(
          english: '${PremiumEntitlement.trialLimit} sessions',
          hindi: '${PremiumEntitlement.trialLimit} सत्र',
        ),
        premium: context.patramText(english: 'Unlimited', hindi: 'असीमित'),
      ),
      (
        feature: 'Smart ID',
        free: context.patramText(
          english: '${PremiumEntitlement.trialLimit} generations',
          hindi: '${PremiumEntitlement.trialLimit} बार',
        ),
        premium: context.patramText(english: 'Unlimited', hindi: 'असीमित'),
      ),
      (
        feature: context.patramText(english: 'PDF tools', hindi: 'PDF उपकरण'),
        free: context.patramText(english: 'Export', hindi: 'निर्यात'),
        premium: context.patramText(
          english: 'Compression & merge',
          hindi: 'कम्प्रेशन और मर्ज',
        ),
      ),
      (
        feature: context.patramText(english: 'Watermark', hindi: 'वॉटरमार्क'),
        free: context.patramText(
          english: 'Patram watermark',
          hindi: 'पत्रम् वॉटरमार्क',
        ),
        premium: context.patramText(
          english: 'Remove or customize',
          hindi: 'हटाएँ या बदलें',
        ),
      ),
      (
        feature: context.patramText(
          english: 'Encrypted backup',
          hindi: 'एन्क्रिप्टेड बैकअप',
        ),
        free: '—',
        premium: context.patramText(
          english: 'Backup & restore',
          hindi: 'बैकअप और रीस्टोर',
        ),
      ),
    ];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          children: [
            _ComparisonRow(
              feature: '',
              free: context.patramText(english: 'Free', hindi: 'मुफ़्त'),
              premium: 'Premium',
              header: true,
            ),
            const Divider(),
            for (final row in rows.indexed) ...[
              _ComparisonRow(
                feature: row.$2.feature,
                free: row.$2.free,
                premium: row.$2.premium,
              ),
              if (row.$1 < rows.length - 1) const Divider(),
            ],
          ],
        ),
      ),
    );
  }
}

final class _ComparisonRow extends StatelessWidget {
  const _ComparisonRow({
    required this.feature,
    required this.free,
    required this.premium,
    this.header = false,
  });

  final String feature;
  final String free;
  final String premium;
  final bool header;

  @override
  Widget build(BuildContext context) {
    final style = header
        ? Theme.of(context).textTheme.labelLarge
        : Theme.of(context).textTheme.bodyMedium;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 4,
            child: Text(
              feature,
              style: header ? style : Theme.of(context).textTheme.labelLarge,
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(free, style: style, textAlign: TextAlign.center),
          ),
          Expanded(
            flex: 3,
            child: Text(premium, style: style, textAlign: TextAlign.center),
          ),
        ],
      ),
    );
  }
}

final class _BillingNotice extends StatelessWidget {
  const _BillingNotice({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.errorContainer,
          borderRadius: BorderRadius.circular(AppRadius.control),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.patramText(
                  english:
                      'Google Play billing is unavailable for this install. Purchases require a Play-distributed test or production build.',
                  hindi:
                      'इस इंस्टॉल के लिए Google Play बिलिंग उपलब्ध नहीं है। खरीद के लिए Play से वितरित टेस्ट या प्रोडक्शन बिल्ड चाहिए।',
                ),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: colors.onErrorContainer,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              SecondaryButton(
                label: context.patramText(
                  english: 'Try Again',
                  hindi: 'फिर प्रयास करें',
                ),
                expand: false,
                onPressed: onRetry,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

final class _LegalLinks extends StatelessWidget {
  const _LegalLinks({required this.onPrivacyPolicy});

  final VoidCallback? onPrivacyPolicy;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.xs,
      children: [
        TextButton.icon(
          onPressed: onPrivacyPolicy,
          icon: const Icon(Icons.privacy_tip_outlined),
          label: Text(
            context.patramText(
              english: 'Privacy Policy',
              hindi: 'गोपनीयता नीति',
            ),
          ),
        ),
        TextButton.icon(
          onPressed: () => unawaited(_openGooglePlayTerms()),
          icon: const Icon(Icons.description_outlined),
          label: Text(
            context.patramText(
              english: 'Google Play Terms',
              hindi: 'Google Play की शर्तें',
            ),
          ),
        ),
      ],
    );
  }
}

Future<void> _openSubscriptionManagement() {
  return launchUrl(
    Uri.parse(
      'https://play.google.com/store/account/subscriptions'
      '?sku=${PremiumProducts.monthlySubscriptionId}'
      '&package=${PremiumProducts.androidPackageName}',
    ),
    mode: LaunchMode.externalApplication,
  );
}

Future<void> _openGooglePlayTerms() {
  return launchUrl(
    Uri.https('play.google.com', '/about/play-terms/'),
    mode: LaunchMode.externalApplication,
  );
}
