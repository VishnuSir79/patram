import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:patram/app/router.dart';
import 'package:patram/app/secure_lifecycle_gate.dart';
import 'package:patram/app/theme/app_theme.dart';
import 'package:patram/features/premium/presentation/providers/premium_provider.dart';
import 'package:patram/features/settings/domain/entities/app_settings.dart';
import 'package:patram/features/settings/presentation/providers/settings_provider.dart';
import 'package:patram/features/settings/presentation/widgets/app_lock_gate.dart';

class PatramApp extends ConsumerWidget {
  const PatramApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    final settings = ref.watch(
      settingsControllerProvider.select((state) => state.settings),
    );
    ref.watch(premiumControllerProvider.select((state) => state.revision));

    return MaterialApp.router(
      onGenerateTitle: (context) =>
          Localizations.localeOf(context).languageCode == 'hi'
          ? 'पत्रम्'
          : 'Patram',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: switch (settings.appearance) {
        AppAppearance.system => ThemeMode.system,
        AppAppearance.light => ThemeMode.light,
        AppAppearance.dark => ThemeMode.dark,
      },
      locale: Locale(settings.language == AppLanguage.hindi ? 'hi' : 'en'),
      supportedLocales: const [Locale('en'), Locale('hi')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      builder: (context, child) {
        return SecureLifecycleGate(
          child: AppLockGate(child: child ?? const SizedBox.shrink()),
        );
      },
      routerConfig: router,
    );
  }
}
