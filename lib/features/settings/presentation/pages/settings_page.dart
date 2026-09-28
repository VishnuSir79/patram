import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:patram/app/theme/spacing.dart';
import 'package:patram/core/localization/patram_localizations.dart';
import 'package:patram/core/widgets/error_view.dart';
import 'package:patram/core/widgets/loading_view.dart';
import 'package:patram/core/widgets/patram_app_bar.dart';
import 'package:patram/core/widgets/patram_scaffold.dart';
import 'package:patram/core/widgets/section_header.dart';
import 'package:patram/features/settings/domain/entities/app_settings.dart';
import 'package:patram/features/settings/presentation/providers/settings_provider.dart';
import 'package:patram/features/settings/presentation/providers/settings_state.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({
    required this.onPrivacyPolicy,
    this.onEncryptedBackup,
    this.onPremium,
    this.onPdfMerge,
    this.onSupportAbout,
    this.onErased,
    this.onDeveloperScannerLab,
    super.key,
  });

  final VoidCallback onPrivacyPolicy;
  final VoidCallback? onEncryptedBackup;
  final VoidCallback? onPremium;
  final VoidCallback? onPdfMerge;
  final VoidCallback? onSupportAbout;
  final VoidCallback? onErased;
  final VoidCallback? onDeveloperScannerLab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(settingsControllerProvider);
    final controller = ref.read(settingsControllerProvider.notifier);
    return PatramScaffold(
      appBar: PatramAppBar(
        title: context.patramText(english: 'Settings', hindi: 'सेटिंग्स'),
      ),
      body: switch (state.status) {
        SettingsStatus.loading => LoadingView(
          message: context.patramText(
            english: 'Opening settings…',
            hindi: 'सेटिंग्स खोली जा रही हैं…',
          ),
        ),
        SettingsStatus.failure => ErrorView(
          title: context.patramText(
            english: 'Settings unavailable',
            hindi: 'सेटिंग्स उपलब्ध नहीं हैं',
          ),
          message: state.failureMessage ?? 'Your settings could not be opened.',
          retryLabel: context.patramText(
            english: 'Try Again',
            hindi: 'फिर प्रयास करें',
          ),
          onRetry: () => unawaited(controller.load()),
        ),
        SettingsStatus.ready => Stack(
          children: [
            ListView(
              padding: const EdgeInsets.only(
                top: AppSpacing.md,
                bottom: AppSpacing.xxl,
              ),
              children: [
                SectionHeader(
                  title: context.patramText(
                    english: 'Appearance',
                    hindi: 'दिखावट',
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                SegmentedButton<AppAppearance>(
                  segments: [
                    ButtonSegment(
                      value: AppAppearance.system,
                      icon: const Icon(Icons.brightness_auto_outlined),
                      label: Text(
                        context.patramText(english: 'System', hindi: 'सिस्टम'),
                      ),
                    ),
                    ButtonSegment(
                      value: AppAppearance.light,
                      icon: const Icon(Icons.light_mode_outlined),
                      label: Text(
                        context.patramText(english: 'Light', hindi: 'हल्का'),
                      ),
                    ),
                    ButtonSegment(
                      value: AppAppearance.dark,
                      icon: const Icon(Icons.dark_mode_outlined),
                      label: Text(
                        context.patramText(english: 'Dark', hindi: 'गहरा'),
                      ),
                    ),
                  ],
                  selected: {state.settings.appearance},
                  onSelectionChanged: state.isBusy
                      ? null
                      : (value) =>
                            unawaited(controller.setAppearance(value.single)),
                ),
                const SizedBox(height: AppSpacing.xl),
                SectionHeader(
                  title: context.patramText(
                    english: 'Patram Plan',
                    hindi: 'पत्रम् प्लान',
                  ),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.workspace_premium_outlined),
                  title: Text(
                    context.patramText(
                      english: 'Patram Premium',
                      hindi: 'पत्रम् प्रीमियम',
                    ),
                  ),
                  subtitle: Text(
                    context.patramText(
                      english:
                          'View trial limits, subscription status, purchase, or restore',
                      hindi:
                          'ट्रायल सीमा, सदस्यता स्थिति, खरीद या पुनर्स्थापना देखें',
                    ),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: onPremium,
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.call_merge_rounded),
                  title: Text(
                    context.patramText(
                      english: 'Merge PDFs',
                      hindi: 'PDF जोड़ें',
                    ),
                  ),
                  subtitle: Text(
                    context.patramText(
                      english: 'Combine PDF files with Patram Premium',
                      hindi: 'पत्रम् प्रीमियम से PDF फ़ाइलें जोड़ें',
                    ),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: onPdfMerge,
                ),
                const SizedBox(height: AppSpacing.xl),
                SectionHeader(
                  title: context.patramText(english: 'Language', hindi: 'भाषा'),
                ),
                const SizedBox(height: AppSpacing.sm),
                SegmentedButton<AppLanguage>(
                  segments: const [
                    ButtonSegment(
                      value: AppLanguage.english,
                      label: Text('English'),
                    ),
                    ButtonSegment(
                      value: AppLanguage.hindi,
                      label: Text('हिन्दी'),
                    ),
                  ],
                  selected: {state.settings.language},
                  onSelectionChanged: state.isBusy
                      ? null
                      : (value) =>
                            unawaited(controller.setLanguage(value.single)),
                ),
                const SizedBox(height: AppSpacing.xl),
                SectionHeader(
                  title: context.patramText(
                    english: 'Security',
                    hindi: 'सुरक्षा',
                  ),
                ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    context.patramText(english: 'App Lock', hindi: 'ऐप लॉक'),
                  ),
                  subtitle: Text(
                    state.securityCapability.deviceAuthenticationAvailable
                        ? context.patramText(
                            english:
                                'Require device authentication when Patram reopens',
                            hindi:
                                'Patram दोबारा खुलने पर डिवाइस प्रमाणीकरण माँगें',
                          )
                        : context.patramText(
                            english: 'Set up a device screen lock to enable',
                            hindi:
                                'चालू करने के लिए डिवाइस स्क्रीन लॉक सेट करें',
                          ),
                  ),
                  value: state.settings.appLockEnabled,
                  onChanged:
                      state.isBusy ||
                          !state
                              .securityCapability
                              .deviceAuthenticationAvailable
                      ? null
                      : (value) => unawaited(controller.setAppLock(value)),
                ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    context.patramText(
                      english: 'Biometric Lock',
                      hindi: 'बायोमेट्रिक लॉक',
                    ),
                  ),
                  subtitle: Text(
                    state.securityCapability.biometricsEnrolled
                        ? context.patramText(
                            english:
                                'Use enrolled biometrics without device PIN fallback',
                            hindi:
                                'डिवाइस PIN विकल्प के बिना पंजीकृत बायोमेट्रिक उपयोग करें',
                          )
                        : context.patramText(
                            english: 'No enrolled biometric is available',
                            hindi: 'कोई पंजीकृत बायोमेट्रिक उपलब्ध नहीं है',
                          ),
                  ),
                  value: state.settings.biometricOnly,
                  onChanged:
                      state.isBusy ||
                          !state.securityCapability.biometricsEnrolled
                      ? null
                      : (value) =>
                            unawaited(controller.setBiometricOnly(value)),
                ),
                if (state.failureMessage case final message?)
                  Text(
                    message,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                const SizedBox(height: AppSpacing.xl),
                SectionHeader(
                  title: context.patramText(
                    english: 'Continuity',
                    hindi: 'सुरक्षित प्रति',
                  ),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.enhanced_encryption_outlined),
                  title: Text(
                    context.patramText(
                      english: 'Encrypted Backup',
                      hindi: 'एन्क्रिप्टेड बैकअप',
                    ),
                  ),
                  subtitle: Text(
                    context.patramText(
                      english:
                          'Create or restore a manual, passphrase-protected archive',
                      hindi:
                          'मैन्युअल, पासफ़्रेज़-सुरक्षित आर्काइव बनाएँ या पुनर्स्थापित करें',
                    ),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: onEncryptedBackup,
                ),
                const SizedBox(height: AppSpacing.xl),
                SectionHeader(
                  title: context.patramText(
                    english: 'Storage',
                    hindi: 'स्टोरेज',
                  ),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.folder_outlined),
                  title: Text(
                    context.patramText(
                      english: 'Saved documents',
                      hindi: 'सहेजे गए दस्तावेज़',
                    ),
                  ),
                  trailing: Text(
                    _formatBytes(state.storageUsage.documentBytes),
                  ),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.storage_outlined),
                  title: Text(
                    context.patramText(
                      english: 'Storage usage',
                      hindi: 'स्टोरेज उपयोग',
                    ),
                  ),
                  trailing: Text(_formatBytes(state.storageUsage.totalBytes)),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.cleaning_services_outlined),
                  title: Text(
                    context.patramText(
                      english: 'Clear cache',
                      hindi: 'कैश साफ़ करें',
                    ),
                  ),
                  subtitle: Text(
                    context.patramText(
                      english:
                          '${_formatBytes(state.storageUsage.cacheBytes)} · Saved documents are kept',
                      hindi:
                          '${_formatBytes(state.storageUsage.cacheBytes)} · सहेजे गए दस्तावेज़ सुरक्षित रहेंगे',
                    ),
                  ),
                  onTap: state.isBusy
                      ? null
                      : () => _confirmClearCache(context, controller),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    Icons.delete_forever_outlined,
                    color: Theme.of(context).colorScheme.error,
                  ),
                  title: Text(
                    context.patramText(
                      english: 'Erase all data',
                      hindi: 'सारा डेटा मिटाएँ',
                    ),
                  ),
                  subtitle: Text(
                    context.patramText(
                      english:
                          'Permanently remove documents, Trash, drafts, settings, and encryption keys',
                      hindi:
                          'दस्तावेज़, ट्रैश, ड्राफ़्ट, सेटिंग्स और एन्क्रिप्शन कुंजियाँ स्थायी रूप से मिटाएँ',
                    ),
                  ),
                  onTap: state.isBusy
                      ? null
                      : () => _confirmEraseAll(context, controller, onErased),
                ),
                const SizedBox(height: AppSpacing.xl),
                SectionHeader(
                  title: context.patramText(english: 'About', hindi: 'परिचय'),
                ),
                if (kDebugMode && onDeveloperScannerLab != null)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.science_outlined),
                    title: const Text('Developer Scanner Lab'),
                    subtitle: const Text(
                      'Debug-only scanner geometry and enhancement diagnostics',
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: onDeveloperScannerLab,
                  ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.info_outline_rounded),
                  title: Text(
                    context.patramText(english: 'Version', hindi: 'संस्करण'),
                  ),
                  trailing: Text(
                    '${state.packageInfo.version} (${state.packageInfo.buildNumber})',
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
                  leading: const Icon(Icons.support_agent_outlined),
                  title: Text(
                    context.patramText(
                      english: 'Support & About',
                      hindi: 'सहायता और परिचय',
                    ),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: onSupportAbout,
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.balance_outlined),
                  title: Text(
                    context.patramText(english: 'Licenses', hindi: 'लाइसेंस'),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => showLicensePage(
                    context: context,
                    applicationName: 'Patram',
                    applicationVersion:
                        '${state.packageInfo.version} (${state.packageInfo.buildNumber})',
                  ),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.code_rounded),
                  title: Text(
                    context.patramText(
                      english: 'Open Source Notices',
                      hindi: 'ओपन सोर्स सूचनाएँ',
                    ),
                  ),
                  subtitle: Text(
                    context.patramText(
                      english: 'Flutter and package acknowledgements',
                      hindi: 'Flutter और पैकेज आभार',
                    ),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => showLicensePage(
                    context: context,
                    applicationName: 'Patram',
                    applicationVersion: state.packageInfo.version,
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                SectionHeader(
                  title: context.patramText(english: 'Future', hindi: 'भविष्य'),
                ),
                _FutureSetting(
                  icon: Icons.cloud_outlined,
                  title: context.patramText(
                    english: 'Cloud Backup',
                    hindi: 'क्लाउड बैकअप',
                  ),
                ),
                _FutureSetting(
                  icon: Icons.sync_rounded,
                  title: context.patramText(english: 'Sync', hindi: 'सिंक'),
                ),
                _FutureSetting(
                  icon: Icons.auto_awesome_outlined,
                  title: context.patramText(
                    english: 'AI Features',
                    hindi: 'AI सुविधाएँ',
                  ),
                ),
              ],
            ),
            if (state.isBusy) const LinearProgressIndicator(),
          ],
        ),
      },
    );
  }
}

Future<void> _confirmEraseAll(
  BuildContext context,
  SettingsController controller,
  VoidCallback? onErased,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(
        context.patramText(
          english: 'Erase all Patram data?',
          hindi: 'Patram का सारा डेटा मिटाएँ?',
        ),
      ),
      content: Text(
        context.patramText(
          english:
              'This permanently deletes saved documents, Trash, active work, settings, and encryption keys. This cannot be undone.',
          hindi:
              'यह सहेजे गए दस्तावेज़, ट्रैश, सक्रिय कार्य, सेटिंग्स और एन्क्रिप्शन कुंजियाँ स्थायी रूप से मिटा देगा। इसे वापस नहीं किया जा सकता।',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(
            context.patramText(english: 'Cancel', hindi: 'रद्द करें'),
          ),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(
            context.patramText(
              english: 'Erase Everything',
              hindi: 'सब कुछ मिटाएँ',
            ),
          ),
        ),
      ],
    ),
  );
  if ((confirmed ?? false) && await controller.eraseAllData()) {
    onErased?.call();
  }
}

class _FutureSetting extends StatelessWidget {
  const _FutureSetting({required this.icon, required this.title});

  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      enabled: false,
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon),
      title: Text(title),
      subtitle: Text(
        context.patramText(
          english: 'Not available in this version',
          hindi: 'इस संस्करण में उपलब्ध नहीं है',
        ),
      ),
    );
  }
}

Future<void> _confirmClearCache(
  BuildContext context,
  SettingsController controller,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(
        context.patramText(english: 'Clear cache?', hindi: 'कैश साफ़ करें?'),
      ),
      content: Text(
        context.patramText(
          english:
              'Temporary previews will be removed. Saved Library documents and active scan pages will be kept.',
          hindi:
              'अस्थायी पूर्वावलोकन हटा दिए जाएँगे। सहेजे गए लाइब्रेरी दस्तावेज़ और सक्रिय स्कैन पृष्ठ सुरक्षित रहेंगे।',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(
            context.patramText(english: 'Cancel', hindi: 'रद्द करें'),
          ),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(context.patramText(english: 'Clear', hindi: 'साफ़ करें')),
        ),
      ],
    ),
  );
  if (confirmed ?? false) {
    await controller.clearCache();
  }
}

String _formatBytes(int bytes) {
  const units = ['B', 'KB', 'MB', 'GB'];
  var value = bytes.toDouble();
  var unit = 0;
  while (value >= 1024 && unit < units.length - 1) {
    value /= 1024;
    unit += 1;
  }
  final digits = unit == 0 || value >= 10 ? 0 : 1;
  return '${value.toStringAsFixed(digits)} ${units[unit]}';
}
