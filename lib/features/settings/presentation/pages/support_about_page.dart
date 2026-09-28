import 'package:flutter/material.dart';
import 'package:patram/app/theme/spacing.dart';
import 'package:patram/core/localization/patram_localizations.dart';
import 'package:patram/core/widgets/patram_app_bar.dart';
import 'package:patram/core/widgets/patram_scaffold.dart';
import 'package:patram/core/widgets/section_header.dart';
import 'package:patram/features/settings/domain/entities/app_settings.dart';
import 'package:patram/features/settings/domain/entities/patram_contact.dart';
import 'package:url_launcher/url_launcher.dart';

final class SupportAboutPage extends StatelessWidget {
  const SupportAboutPage({
    required this.packageInfo,
    required this.onPrivacyPolicy,
    super.key,
  });

  final PatramPackageInfo packageInfo;
  final VoidCallback onPrivacyPolicy;

  @override
  Widget build(BuildContext context) {
    return PatramScaffold(
      appBar: PatramAppBar(
        title: context.patramText(
          english: 'Support & About',
          hindi: 'सहायता और परिचय',
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        children: [
          Center(
            child: Image.asset(
              'assets/brand/patram_app_icon.png',
              width: AppSpacing.hero,
              height: AppSpacing.hero,
              semanticLabel: context.patramText(
                english: 'Patram logo',
                hindi: 'पत्रम् लोगो',
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          SectionHeader(
            title: context.patramText(english: 'Patram', hindi: 'पत्रम्'),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            context.patramText(
              english: 'Every Document Has A Story.',
              hindi: 'हर दस्तावेज़ की अपनी कहानी है।',
            ),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            context.patramText(
              english:
                  'Private, searchable document control on your Android device.',
              hindi:
                  'आपके Android डिवाइस पर निजी और खोजने योग्य दस्तावेज़ नियंत्रण।',
            ),
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          const SizedBox(height: AppSpacing.lg),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.info_outline_rounded),
            title: Text(
              context.patramText(english: 'Version', hindi: 'संस्करण'),
            ),
            subtitle: Text(
              '${packageInfo.version} (${packageInfo.buildNumber})',
            ),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.privacy_tip_outlined),
            title: Text(
              context.patramText(
                english: 'Privacy Policy',
                hindi: 'गोपनीयता नीति',
              ),
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: onPrivacyPolicy,
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.mail_outline_rounded),
            title: Text(
              context.patramText(
                english: 'Contact Support',
                hindi: 'सहायता से संपर्क करें',
              ),
            ),
            subtitle: const Text('support@patram.app'),
            trailing: const Icon(Icons.open_in_new_rounded),
            onTap: () => launchUrl(
              PatramContact.supportEmailUri,
              mode: LaunchMode.externalApplication,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          SectionHeader(
            title: context.patramText(
              english: 'Privacy-safe diagnostics',
              hindi: 'गोपनीयता-सुरक्षित जानकारी',
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            context.patramText(
              english:
                  'When requesting help, share only the app version, Android version, and a description of the problem.',
              hindi:
                  'सहायता माँगते समय केवल ऐप संस्करण, Android संस्करण और समस्या का विवरण साझा करें।',
            ),
          ),
        ],
      ),
    );
  }
}
