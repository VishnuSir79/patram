import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:patram/app/theme/radius.dart';
import 'package:patram/app/theme/spacing.dart';
import 'package:patram/core/localization/patram_localizations.dart';
import 'package:patram/core/widgets/error_view.dart';
import 'package:patram/core/widgets/loading_view.dart';
import 'package:patram/core/widgets/patram_app_bar.dart';
import 'package:patram/core/widgets/patram_scaffold.dart';
import 'package:patram/core/widgets/primary_button.dart';
import 'package:patram/core/widgets/secondary_button.dart';
import 'package:patram/core/widgets/section_header.dart';
import 'package:patram/features/encrypted_continuity/domain/entities/backup_archive.dart';
import 'package:patram/features/encrypted_continuity/domain/entities/backup_failure.dart';
import 'package:patram/features/encrypted_continuity/presentation/providers/encrypted_continuity_provider.dart';
import 'package:patram/features/encrypted_continuity/presentation/providers/encrypted_continuity_state.dart';

final class EncryptedBackupPage extends ConsumerWidget {
  const EncryptedBackupPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(encryptedContinuityControllerProvider);
    final controller = ref.read(encryptedContinuityControllerProvider.notifier);
    return PatramScaffold(
      appBar: PatramAppBar(
        title: context.patramText(
          english: 'Encrypted Backup',
          hindi: 'एन्क्रिप्टेड बैकअप',
        ),
      ),
      body: switch (state.status) {
        EncryptedContinuityStatus.loading => LoadingView(
          message: context.patramText(
            english: 'Checking backup status…',
            hindi: 'बैकअप की स्थिति जाँची जा रही है…',
          ),
        ),
        EncryptedContinuityStatus.working => _BackupProgressView(
          state: state,
          onCancel: controller.cancel,
        ),
        EncryptedContinuityStatus.failed => ErrorView(
          title: context.patramText(
            english: 'Backup action did not complete',
            hindi: 'बैकअप कार्य पूरा नहीं हुआ',
          ),
          message: _failureMessage(context, state.failure),
          retryLabel: context.patramText(
            english: 'Back to Backup',
            hindi: 'बैकअप पर लौटें',
          ),
          onRetry: controller.dismissOutcome,
        ),
        _ => _BackupReadyView(state: state, controller: controller),
      },
    );
  }
}

final class _BackupReadyView extends StatelessWidget {
  const _BackupReadyView({required this.state, required this.controller});

  final EncryptedContinuityState state;
  final EncryptedContinuityController controller;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
      children: [
        _StatusCard(state: state),
        const SizedBox(height: AppSpacing.xl),
        SectionHeader(
          title: context.patramText(
            english: 'Manual, private recovery',
            hindi: 'मैन्युअल, निजी रिकवरी',
          ),
          supportingText: context.patramText(
            english:
                'Patram creates a portable AES-256-GCM archive on this device. You choose its destination through Android. Patram never uploads it.',
            hindi:
                'पत्रम् इस डिवाइस पर पोर्टेबल AES-256-GCM आर्काइव बनाता है। इसका स्थान आप Android के माध्यम से चुनते हैं। पत्रम् इसे अपलोड नहीं करता।',
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        PrimaryButton(
          label: context.patramText(
            english: 'Back Up Now',
            hindi: 'अभी बैकअप लें',
          ),
          icon: Icons.enhanced_encryption_outlined,
          onPressed: () => unawaited(_createBackup(context, controller)),
        ),
        const SizedBox(height: AppSpacing.sm),
        SecondaryButton(
          label: context.patramText(
            english: 'Restore Backup',
            hindi: 'बैकअप पुनर्स्थापित करें',
          ),
          icon: Icons.settings_backup_restore_rounded,
          onPressed: () => unawaited(_restoreBackup(context, controller)),
        ),
        const SizedBox(height: AppSpacing.xl),
        _BoundaryNotice(),
        if (state.status == EncryptedContinuityStatus.completed ||
            state.status == EncryptedContinuityStatus.cancelled ||
            state.status == EncryptedContinuityStatus.interrupted) ...[
          const SizedBox(height: AppSpacing.lg),
          SecondaryButton(
            label: context.patramText(
              english: 'Dismiss Status',
              hindi: 'स्थिति बंद करें',
            ),
            expand: false,
            onPressed: controller.dismissOutcome,
          ),
        ],
      ],
    );
  }
}

final class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.state});

  final EncryptedContinuityState state;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final (icon, title, message) = switch (state.status) {
      EncryptedContinuityStatus.interrupted => (
        Icons.pause_circle_outline_rounded,
        context.patramText(
          english: 'Previous operation interrupted',
          hindi: 'पिछला कार्य बाधित हुआ',
        ),
        context.patramText(
          english:
              'Your Library is unchanged. For security, enter the passphrase again to retry.',
          hindi:
              'आपकी लाइब्रेरी बदली नहीं है। सुरक्षा के लिए दोबारा प्रयास करते समय पासफ़्रेज़ फिर से दर्ज करें।',
        ),
      ),
      EncryptedContinuityStatus.completed => (
        Icons.verified_outlined,
        context.patramText(
          english: 'Backup action completed',
          hindi: 'बैकअप कार्य पूरा हुआ',
        ),
        context.patramText(
          english: 'The archive was verified before completion.',
          hindi: 'पूरा होने से पहले आर्काइव सत्यापित किया गया।',
        ),
      ),
      EncryptedContinuityStatus.cancelled => (
        Icons.info_outline_rounded,
        context.patramText(
          english: 'No changes made',
          hindi: 'कोई बदलाव नहीं हुआ',
        ),
        context.patramText(
          english: 'The backup or restore action was cancelled safely.',
          hindi: 'बैकअप या पुनर्स्थापना सुरक्षित रूप से रद्द की गई।',
        ),
      ),
      _ => _freshnessCopy(context, state.backupState),
    };
    return Semantics(
      liveRegion: true,
      container: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(AppRadius.panel),
          border: Border.all(color: colors.outlineVariant),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: colors.primary),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: AppSpacing.xxs),
                    Text(message),
                    if (state.backupState.lastSuccessfulAt
                        case final time?) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        context.patramText(
                          english:
                              'Last completed: ${MaterialLocalizations.of(context).formatShortDate(time.toLocal())}',
                          hindi:
                              'पिछली बार पूरा हुआ: ${MaterialLocalizations.of(context).formatShortDate(time.toLocal())}',
                        ),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

(IconData, String, String) _freshnessCopy(
  BuildContext context,
  BackupState state,
) {
  return switch (state.freshness) {
    BackupFreshness.current => (
      Icons.verified_user_outlined,
      context.patramText(english: 'Backup current', hindi: 'बैकअप वर्तमान है'),
      context.patramText(
        english: 'Your last completed archive matches this Library.',
        hindi: 'पिछला पूरा आर्काइव इस लाइब्रेरी से मेल खाता है।',
      ),
    ),
    BackupFreshness.changesNotBackedUp => (
      Icons.warning_amber_rounded,
      context.patramText(
        english: 'Changes not backed up',
        hindi: 'बदलावों का बैकअप नहीं है',
      ),
      context.patramText(
        english: 'Create a new archive to include recent Library changes.',
        hindi: 'लाइब्रेरी के हाल के बदलाव शामिल करने के लिए नया आर्काइव बनाएँ।',
      ),
    ),
    BackupFreshness.notCreated => (
      Icons.shield_outlined,
      context.patramText(
        english: 'No encrypted backup yet',
        hindi: 'अभी कोई एन्क्रिप्टेड बैकअप नहीं है',
      ),
      context.patramText(
        english: 'Local Only remains active until you create an archive.',
        hindi:
            'जब तक आप आर्काइव नहीं बनाते, केवल स्थानीय संग्रह सक्रिय रहता है।',
      ),
    ),
  };
}

final class _BackupProgressView extends StatelessWidget {
  const _BackupProgressView({required this.state, required this.onCancel});

  final EncryptedContinuityState state;
  final Future<void> Function() onCancel;

  @override
  Widget build(BuildContext context) {
    final progress = state.progress;
    final label = _phaseLabel(context, progress?.phase);
    return Semantics(
      liveRegion: true,
      label: label,
      value: progress == null
          ? null
          : '${(progress.fraction * 100).round()} percent',
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  state.operation == BackupOperationKind.restore
                      ? Icons.settings_backup_restore_rounded
                      : Icons.enhanced_encryption_outlined,
                  size: 48,
                ),
                const SizedBox(height: AppSpacing.lg),
                Text(
                  label,
                  style: Theme.of(context).textTheme.titleLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.md),
                LinearProgressIndicator(
                  value: progress == null || progress.totalBytes <= 0
                      ? null
                      : progress.fraction,
                ),
                const SizedBox(height: AppSpacing.xl),
                SecondaryButton(
                  label: context.patramText(
                    english: 'Cancel',
                    hindi: 'रद्द करें',
                  ),
                  expand: false,
                  onPressed: () => unawaited(onCancel()),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

final class _BoundaryNotice extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.control),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Text(
          context.patramText(
            english:
                'Keep the passphrase somewhere safe. Patram cannot recover it. Restore replaces the current local Library only after the archive is fully authenticated; exported PDFs and other external files are not changed.',
            hindi:
                'पासफ़्रेज़ सुरक्षित स्थान पर रखें। पत्रम् इसे वापस नहीं ला सकता। आर्काइव पूरी तरह प्रमाणित होने के बाद ही पुनर्स्थापना मौजूदा स्थानीय लाइब्रेरी को बदलती है; एक्सपोर्ट की गई PDF और अन्य बाहरी फ़ाइलें नहीं बदलतीं।',
          ),
        ),
      ),
    );
  }
}

Future<void> _createBackup(
  BuildContext context,
  EncryptedContinuityController controller,
) async {
  final values = await _passphraseDialog(context, confirmation: true);
  if (values == null) {
    return;
  }
  await controller.createBackup(
    passphrase: values.$1,
    confirmation: values.$2!,
  );
}

Future<void> _restoreBackup(
  BuildContext context,
  EncryptedContinuityController controller,
) async {
  final values = await _passphraseDialog(context, confirmation: false);
  if (values == null) {
    return;
  }
  await controller.restoreBackup(passphrase: values.$1);
}

Future<(String, String?)?> _passphraseDialog(
  BuildContext context, {
  required bool confirmation,
}) async {
  final passphrase = TextEditingController();
  final repeated = TextEditingController();
  var obscured = true;
  try {
    return await showDialog<(String, String?)>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: Text(
                context.patramText(
                  english: confirmation
                      ? 'Protect encrypted backup'
                      : 'Unlock encrypted backup',
                  hindi: confirmation
                      ? 'एन्क्रिप्टेड बैकअप सुरक्षित करें'
                      : 'एन्क्रिप्टेड बैकअप खोलें',
                ),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      context.patramText(
                        english:
                            'Use at least 12 characters. The passphrase is never saved by Patram.',
                        hindi:
                            'कम से कम 12 अक्षर उपयोग करें। पत्रम् पासफ़्रेज़ को कभी सहेजता नहीं है।',
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    TextField(
                      controller: passphrase,
                      obscureText: obscured,
                      autofocus: true,
                      textInputAction: confirmation
                          ? TextInputAction.next
                          : TextInputAction.done,
                      autofillHints: const [AutofillHints.password],
                      decoration: InputDecoration(
                        labelText: context.patramText(
                          english: 'Backup passphrase',
                          hindi: 'बैकअप पासफ़्रेज़',
                        ),
                        suffixIcon: IconButton(
                          tooltip: context.patramText(
                            english: obscured
                                ? 'Show passphrase'
                                : 'Hide passphrase',
                            hindi: obscured
                                ? 'पासफ़्रेज़ दिखाएँ'
                                : 'पासफ़्रेज़ छिपाएँ',
                          ),
                          onPressed: () => setState(() => obscured = !obscured),
                          icon: Icon(
                            obscured
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                        ),
                      ),
                    ),
                    if (confirmation) ...[
                      const SizedBox(height: AppSpacing.sm),
                      TextField(
                        controller: repeated,
                        obscureText: obscured,
                        textInputAction: TextInputAction.done,
                        decoration: InputDecoration(
                          labelText: context.patramText(
                            english: 'Confirm passphrase',
                            hindi: 'पासफ़्रेज़ की पुष्टि करें',
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(
                    context.patramText(english: 'Cancel', hindi: 'रद्द करें'),
                  ),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(
                    context,
                  ).pop((passphrase.text, confirmation ? repeated.text : null)),
                  child: Text(
                    context.patramText(
                      english: confirmation ? 'Continue' : 'Select Archive',
                      hindi: confirmation ? 'जारी रखें' : 'आर्काइव चुनें',
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  } finally {
    passphrase.dispose();
    repeated.dispose();
  }
}

String _phaseLabel(BuildContext context, BackupOperationPhase? phase) {
  return switch (phase) {
    BackupOperationPhase.derivingKey => context.patramText(
      english: 'Securing your passphrase…',
      hindi: 'आपका पासफ़्रेज़ सुरक्षित किया जा रहा है…',
    ),
    BackupOperationPhase.encrypting => context.patramText(
      english: 'Encrypting Library…',
      hindi: 'लाइब्रेरी एन्क्रिप्ट की जा रही है…',
    ),
    BackupOperationPhase.awaitingDestination => context.patramText(
      english: 'Choose where to save the archive',
      hindi: 'आर्काइव सहेजने का स्थान चुनें',
    ),
    BackupOperationPhase.readingArchive => context.patramText(
      english: 'Opening encrypted archive…',
      hindi: 'एन्क्रिप्टेड आर्काइव खोला जा रहा है…',
    ),
    BackupOperationPhase.verifying => context.patramText(
      english: 'Verifying and decrypting archive…',
      hindi: 'आर्काइव सत्यापित और डिक्रिप्ट किया जा रहा है…',
    ),
    BackupOperationPhase.committing => context.patramText(
      english: 'Replacing local Library safely…',
      hindi: 'स्थानीय लाइब्रेरी सुरक्षित रूप से बदली जा रही है…',
    ),
    _ => context.patramText(
      english: 'Preparing encrypted backup…',
      hindi: 'एन्क्रिप्टेड बैकअप तैयार हो रहा है…',
    ),
  };
}

String _failureMessage(BuildContext context, BackupFailure? failure) {
  return switch (failure?.kind) {
    BackupFailureKind.invalidPassphrase => context.patramText(
      english: 'Use a matching passphrase between 12 and 256 characters.',
      hindi: '12 से 256 अक्षरों का मेल खाता पासफ़्रेज़ उपयोग करें।',
    ),
    BackupFailureKind.premiumRequired => context.patramText(
      english:
          'Encrypted backup and restore require an active Patram Premium subscription.',
      hindi:
          'एन्क्रिप्टेड बैकअप और पुनर्स्थापना के लिए सक्रिय पत्रम् प्रीमियम सदस्यता आवश्यक है।',
    ),
    BackupFailureKind.wrongPassphraseOrTampered => context.patramText(
      english:
          'The passphrase is incorrect, or the archive was changed or damaged. Your Library is unchanged.',
      hindi:
          'पासफ़्रेज़ गलत है या आर्काइव बदला अथवा क्षतिग्रस्त हुआ है। आपकी लाइब्रेरी बदली नहीं है।',
    ),
    BackupFailureKind.unsupportedVersion => context.patramText(
      english:
          'This archive was created by an unsupported Patram backup version. Your Library is unchanged.',
      hindi:
          'यह आर्काइव असमर्थित पत्रम् बैकअप संस्करण से बना है। आपकी लाइब्रेरी बदली नहीं है।',
    ),
    BackupFailureKind.insufficientStorage => context.patramText(
      english: 'There is not enough free storage to complete this safely.',
      hindi:
          'इसे सुरक्षित रूप से पूरा करने के लिए पर्याप्त खाली स्टोरेज नहीं है।',
    ),
    BackupFailureKind.destinationUnavailable => context.patramText(
      english: 'Android could not access the selected file location.',
      hindi: 'Android चुने हुए फ़ाइल स्थान तक नहीं पहुँच सका।',
    ),
    _ => context.patramText(
      english:
          'Patram could not complete this backup action. Your existing Library is unchanged.',
      hindi:
          'पत्रम् यह बैकअप कार्य पूरा नहीं कर सका। आपकी मौजूदा लाइब्रेरी बदली नहीं है।',
    ),
  };
}
