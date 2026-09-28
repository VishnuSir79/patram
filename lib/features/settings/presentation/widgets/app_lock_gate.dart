import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:patram/app/theme/spacing.dart';
import 'package:patram/core/localization/patram_localizations.dart';
import 'package:patram/core/widgets/loading_view.dart';
import 'package:patram/core/widgets/primary_button.dart';
import 'package:patram/features/settings/presentation/providers/settings_provider.dart';
import 'package:patram/features/settings/presentation/providers/settings_state.dart';

class AppLockGate extends ConsumerStatefulWidget {
  const AppLockGate({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends ConsumerState<AppLockGate>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      final settings = ref.read(settingsControllerProvider).settings;
      if (settings.appLockEnabled) {
        ref.read(appLockControllerProvider.notifier).lock();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final settingsState = ref.watch(
      settingsControllerProvider.select(
        (state) => (
          status: state.status,
          settings: state.settings,
          failureMessage: state.status == SettingsStatus.failure
              ? state.failureMessage
              : null,
        ),
      ),
    );
    final lockState = ref.watch(appLockControllerProvider);
    if (settingsState.status == SettingsStatus.loading) {
      return ColoredBox(
        color: Colors.transparent,
        child: LoadingView(
          message: context.patramText(
            english: 'Protecting your library…',
            hindi: 'आपकी लाइब्रेरी सुरक्षित की जा रही है…',
          ),
        ),
      );
    }
    if (settingsState.status == SettingsStatus.failure) {
      return _LockedSurface(
        message: context.patramText(
          english: 'Patram could not verify your App Lock setting.',
          hindi: 'Patram आपकी ऐप लॉक सेटिंग की पुष्टि नहीं कर सका।',
        ),
        buttonLabel: context.patramText(
          english: 'Try Again',
          hindi: 'फिर प्रयास करें',
        ),
        isBusy: false,
        onUnlock: () =>
            unawaited(ref.read(settingsControllerProvider.notifier).load()),
      );
    }
    if (!lockState.initialized) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref
              .read(appLockControllerProvider.notifier)
              .initialize(enabled: settingsState.settings.appLockEnabled);
        }
      });
      return ColoredBox(
        color: Colors.transparent,
        child: LoadingView(
          message: context.patramText(
            english: 'Protecting your library…',
            hindi: 'आपकी लाइब्रेरी सुरक्षित की जा रही है…',
          ),
        ),
      );
    }
    if (!settingsState.settings.appLockEnabled ||
        lockState.status == AppLockStatus.unlocked) {
      return widget.child;
    }
    return _LockedSurface(
      message:
          lockState.message ??
          context.patramText(
            english: 'Your local documents are locked.',
            hindi: 'आपके स्थानीय दस्तावेज़ लॉक हैं।',
          ),
      buttonLabel: context.patramText(
        english: 'Unlock Patram',
        hindi: 'पत्रम् अनलॉक करें',
      ),
      isBusy: lockState.status == AppLockStatus.authenticating,
      onUnlock: () => unawaited(
        ref
            .read(appLockControllerProvider.notifier)
            .unlock(biometricOnly: settingsState.settings.biometricOnly),
      ),
    );
  }
}

class _LockedSurface extends StatelessWidget {
  const _LockedSurface({
    required this.message,
    required this.buttonLabel,
    required this.isBusy,
    required this.onUnlock,
  });

  final String message;
  final String buttonLabel;
  final bool isBusy;
  final VoidCallback onUnlock;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.surface,
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.xxl),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.lock_outline_rounded,
                    size: AppSpacing.hero,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  Text(
                    context.patramText(english: 'Patram', hindi: 'पत्रम्'),
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  PrimaryButton(
                    label: buttonLabel,
                    icon: Icons.fingerprint_rounded,
                    isLoading: isBusy,
                    onPressed: onUnlock,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
