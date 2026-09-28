import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:patram/app/theme/spacing.dart';
import 'package:patram/core/localization/patram_localizations.dart';
import 'package:patram/core/widgets/patram_app_bar.dart';
import 'package:patram/core/widgets/patram_scaffold.dart';
import 'package:patram/core/widgets/primary_button.dart';
import 'package:patram/core/widgets/secondary_button.dart';
import 'package:patram/features/welcome/presentation/providers/onboarding_provider.dart';

final class PrivacyOnboardingPage extends ConsumerWidget {
  const PrivacyOnboardingPage({
    required this.onAccepted,
    this.onEncryptedBackup,
    super.key,
  });

  final VoidCallback onAccepted;
  final VoidCallback? onEncryptedBackup;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(onboardingControllerProvider);
    final busy = state.isLoading;
    return PatramScaffold(
      appBar: PatramAppBar(
        title: context.patramText(english: 'Privacy', hindi: 'गोपनीयता'),
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
        children: [
          Icon(
            Icons.shield_outlined,
            size: 64,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            context.patramText(
              english: 'Your documents stay under your control',
              hindi: 'आपके दस्तावेज़ आपके नियंत्रण में रहते हैं',
            ),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: AppSpacing.lg),
          _PrivacyPoint(
            icon: Icons.lock_outline_rounded,
            title: context.patramText(
              english: 'Encrypted on this device',
              hindi: 'इस डिवाइस पर एन्क्रिप्टेड',
            ),
            body: context.patramText(
              english:
                  'Saved images, document text, and metadata are protected at rest.',
              hindi:
                  'सहेजी गई छवियाँ, दस्तावेज़ का पाठ और मेटाडेटा सुरक्षित रूप से एन्क्रिप्ट किए जाते हैं।',
            ),
          ),
          _PrivacyPoint(
            icon: Icons.cloud_off_outlined,
            title: context.patramText(
              english: 'Local by default',
              hindi: 'डिफ़ॉल्ट रूप से स्थानीय',
            ),
            body: context.patramText(
              english:
                  'Patram never uploads documents or recognized text. Internet access supports Google Play billing, secure Premium verification, and limited ML Kit diagnostics. Local Only remains the document default.',
              hindi:
                  'Patram दस्तावेज़ या पहचाना गया पाठ अपलोड नहीं करता। इंटरनेट Google Play बिलिंग, सुरक्षित Premium सत्यापन और सीमित ML Kit निदान के लिए उपयोग होता है। दस्तावेज़ डिफ़ॉल्ट रूप से स्थानीय रहते हैं।',
            ),
          ),
          _PrivacyPoint(
            icon: Icons.backup_outlined,
            title: context.patramText(
              english: 'Backup is your choice',
              hindi: 'बैकअप आपका विकल्प है',
            ),
            body: context.patramText(
              english:
                  'Without an exported encrypted backup, uninstalling Patram or losing this device can permanently remove your documents. A backup is protected by a passphrase that Patram cannot recover.',
              hindi:
                  'निर्यात किए गए एन्क्रिप्टेड बैकअप के बिना Patram हटाने या डिवाइस खोने पर दस्तावेज़ हमेशा के लिए मिट सकते हैं। बैकअप उस पासफ़्रेज़ से सुरक्षित है जिसे Patram वापस नहीं ला सकता।',
            ),
          ),
          _PrivacyPoint(
            icon: Icons.fact_check_outlined,
            title: context.patramText(
              english: 'Review recognized text',
              hindi: 'पहचाने गए पाठ की समीक्षा करें',
            ),
            body: context.patramText(
              english:
                  'On-device OCR can be wrong. Review and edit important text before relying on it.',
              hindi:
                  'डिवाइस पर OCR गलत हो सकता है। महत्वपूर्ण पाठ पर भरोसा करने से पहले उसकी समीक्षा और संपादन करें।',
            ),
          ),
          _PrivacyPoint(
            icon: Icons.analytics_outlined,
            title: context.patramText(
              english: 'Limited OCR diagnostics',
              hindi: 'सीमित OCR निदान',
            ),
            body: context.patramText(
              english:
                  'ML Kit keeps document images and recognized text on-device. Its SDK may send encrypted device, app, performance, feature-usage, and error metrics to Google for diagnostics.',
              hindi:
                  'ML Kit दस्तावेज़ की छवियों और पहचाने गए पाठ को डिवाइस पर रखता है। उसका SDK निदान के लिए एन्क्रिप्टेड डिवाइस, ऐप, प्रदर्शन, फ़ीचर उपयोग और त्रुटि मेट्रिक्स Google को भेज सकता है।',
            ),
          ),
          _PrivacyPoint(
            icon: Icons.person_outline_rounded,
            title: context.patramText(
              english: 'For people aged 13 and over',
              hindi: '13 वर्ष और उससे अधिक आयु के लोगों के लिए',
            ),
            body: context.patramText(
              english:
                  'Patram is not directed to children under 13. Device App Lock is available from Settings.',
              hindi:
                  'Patram 13 वर्ष से कम आयु के बच्चों के लिए निर्देशित नहीं है। डिवाइस ऐप लॉक सेटिंग्स में उपलब्ध है।',
            ),
          ),
          _PrivacyPoint(
            icon: Icons.delete_outline_rounded,
            title: context.patramText(
              english: 'You decide what remains',
              hindi: 'क्या रखना है, यह आप तय करते हैं',
            ),
            body: context.patramText(
              english:
                  'You can restore documents from Trash or permanently erase them.',
              hindi:
                  'आप ट्रैश से दस्तावेज़ वापस ला सकते हैं या उन्हें स्थायी रूप से मिटा सकते हैं।',
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          if (onEncryptedBackup != null) ...[
            SecondaryButton(
              label: context.patramText(
                english: 'Create or Restore Encrypted Backup',
                hindi: 'एन्क्रिप्टेड बैकअप बनाएँ या पुनर्स्थापित करें',
              ),
              icon: Icons.enhanced_encryption_outlined,
              onPressed: busy ? null : onEncryptedBackup,
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          PrimaryButton(
            label: context.patramText(
              english: 'Accept and Continue',
              hindi: 'स्वीकार करें और जारी रखें',
            ),
            icon: Icons.check_rounded,
            isLoading: busy,
            onPressed: busy
                ? null
                : () => unawaited(() async {
                    final accepted = await ref
                        .read(onboardingControllerProvider.notifier)
                        .acceptPrivacy();
                    if (accepted) {
                      onAccepted();
                    }
                  }()),
          ),
        ],
      ),
    );
  }
}

final class _PrivacyPoint extends StatelessWidget {
  const _PrivacyPoint({
    required this.icon,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      leading: Icon(icon),
      title: Text(title),
      subtitle: Text(body),
    );
  }
}
