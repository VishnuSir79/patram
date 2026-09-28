import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patram/features/settings/domain/entities/app_settings.dart';
import 'package:patram/features/settings/domain/repositories/settings_repositories.dart';
import 'package:patram/features/settings/presentation/pages/privacy_policy_page.dart';
import 'package:patram/features/settings/presentation/pages/settings_page.dart';
import 'package:patram/features/settings/presentation/pages/support_about_page.dart';
import 'package:patram/features/settings/presentation/providers/settings_provider.dart';
import 'package:patram/features/settings/presentation/providers/settings_state.dart';

void main() {
  test(
    'persists appearance, language, and authenticated lock settings',
    () async {
      final settings = _SettingsRepository();
      final authentication = _AuthenticationRepository();
      final storage = _StorageRepository();
      final container = ProviderContainer(
        overrides: [
          settingsRepositoryProvider.overrideWithValue(settings),
          deviceAuthenticationRepositoryProvider.overrideWithValue(
            authentication,
          ),
          storageRepositoryProvider.overrideWithValue(storage),
          packageInfoRepositoryProvider.overrideWithValue(
            const _PackageInfoRepository(),
          ),
        ],
      );
      addTearDown(container.dispose);
      final controller = container.read(settingsControllerProvider.notifier);
      await controller.load();

      await controller.setAppearance(AppAppearance.dark);
      await controller.setLanguage(AppLanguage.hindi);
      expect(await controller.setAppLock(true), isTrue);
      expect(await controller.setBiometricOnly(true), isTrue);
      await controller.clearCache();

      expect(settings.value.appearance, AppAppearance.dark);
      expect(settings.value.language, AppLanguage.hindi);
      expect(settings.value.appLockEnabled, isTrue);
      expect(settings.value.biometricOnly, isTrue);
      expect(authentication.requests, [false, true]);
      expect(storage.cleared, isTrue);
    },
  );

  testWidgets('renders production settings sections and changes appearance', (
    tester,
  ) async {
    final settings = _SettingsRepository();
    final authentication = _AuthenticationRepository();
    final storage = _StorageRepository();
    var privacyOpened = false;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          settingsRepositoryProvider.overrideWithValue(settings),
          deviceAuthenticationRepositoryProvider.overrideWithValue(
            authentication,
          ),
          storageRepositoryProvider.overrideWithValue(storage),
          packageInfoRepositoryProvider.overrideWithValue(
            const _PackageInfoRepository(),
          ),
        ],
        child: MaterialApp(
          home: SettingsPage(onPrivacyPolicy: () => privacyOpened = true),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Appearance'), findsOneWidget);
    expect(find.text('Security'), findsOneWidget);

    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    expect(settings.value.appearance, AppAppearance.dark);

    await tester.scrollUntilVisible(find.text('Storage'), 300);
    expect(find.text('Storage'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Privacy Policy'), 300);
    expect(find.text('About'), findsOneWidget);
    await tester.tap(find.text('Privacy Policy'));
    expect(privacyOpened, isTrue);
  });

  testWidgets('renders Patram settings copy in Hindi', (tester) async {
    final settings = _SettingsRepository();
    final authentication = _AuthenticationRepository();
    final storage = _StorageRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          settingsRepositoryProvider.overrideWithValue(settings),
          deviceAuthenticationRepositoryProvider.overrideWithValue(
            authentication,
          ),
          storageRepositoryProvider.overrideWithValue(storage),
          packageInfoRepositoryProvider.overrideWithValue(
            const _PackageInfoRepository(),
          ),
        ],
        child: const MaterialApp(
          locale: Locale('hi'),
          supportedLocales: [Locale('en'), Locale('hi')],
          localizationsDelegates: [
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          home: SettingsPage(onPrivacyPolicy: _noop),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('दिखावट'), findsOneWidget);
    expect(find.text('सुरक्षा'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('स्टोरेज'), 300);
    expect(find.text('स्टोरेज'), findsOneWidget);
  });

  test(
    'non-critical device information does not block App Lock settings',
    () async {
      final container = ProviderContainer(
        overrides: [
          settingsRepositoryProvider.overrideWithValue(_SettingsRepository()),
          deviceAuthenticationRepositoryProvider.overrideWithValue(
            _AuthenticationRepository(),
          ),
          storageRepositoryProvider.overrideWithValue(
            const _FailingStorageRepository(),
          ),
          packageInfoRepositoryProvider.overrideWithValue(
            const _FailingPackageInfoRepository(),
          ),
        ],
      );
      addTearDown(container.dispose);

      await container.read(settingsControllerProvider.notifier).load();
      final state = container.read(settingsControllerProvider);

      expect(state.status, SettingsStatus.ready);
      expect(state.securityCapability.deviceAuthenticationAvailable, isTrue);
      expect(state.failureMessage, isNotNull);
    },
  );

  testWidgets('erase-all requires confirmation and clears owned data', (
    tester,
  ) async {
    final eraser = _EraseAllDataRepository();
    var returnedToWelcome = false;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          settingsRepositoryProvider.overrideWithValue(_SettingsRepository()),
          deviceAuthenticationRepositoryProvider.overrideWithValue(
            _AuthenticationRepository(),
          ),
          storageRepositoryProvider.overrideWithValue(_StorageRepository()),
          packageInfoRepositoryProvider.overrideWithValue(
            const _PackageInfoRepository(),
          ),
          eraseAllDataRepositoryProvider.overrideWithValue(eraser),
        ],
        child: MaterialApp(
          home: SettingsPage(
            onPrivacyPolicy: _noop,
            onErased: () => returnedToWelcome = true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('Erase all data'), 300);
    await tester.tap(find.text('Erase all data'));
    await tester.pumpAndSettle();
    expect(find.text('Erase all Patram data?'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Erase Everything'));
    await tester.pumpAndSettle();

    expect(eraser.calls, 1);
    expect(returnedToWelcome, isTrue);
  });

  testWidgets(
    'support page exposes version, privacy, and safe support guidance',
    (tester) async {
      var privacyOpened = false;
      await tester.pumpWidget(
        MaterialApp(
          home: SupportAboutPage(
            packageInfo: const PatramPackageInfo(
              version: '1.0.0',
              buildNumber: '11',
            ),
            onPrivacyPolicy: () => privacyOpened = true,
          ),
        ),
      );

      expect(find.text('Support & About'), findsOneWidget);
      expect(find.text('Patram'), findsOneWidget);
      expect(find.text('Every Document Has A Story.'), findsOneWidget);
      final logo = tester.widget<Image>(find.byType(Image));
      expect(logo.image, isA<AssetImage>());
      expect(
        (logo.image as AssetImage).assetName,
        'assets/brand/patram_app_icon.png',
      );
      expect(logo.semanticLabel, 'Patram logo');
      expect(find.text('1.0.0 (11)'), findsOneWidget);
      expect(find.text('Contact Support'), findsOneWidget);
      expect(find.text('support@patram.app'), findsOneWidget);

      await tester.tap(find.text('Privacy Policy'));
      expect(privacyOpened, isTrue);
    },
  );

  testWidgets(
    'privacy policy discloses ML Kit, backup, and Google Play processing',
    (tester) async {
      await tester.pumpWidget(const MaterialApp(home: PrivacyPolicyPage()));

      await tester.scrollUntilVisible(find.text('ML Kit diagnostics'), 300);
      expect(find.text('ML Kit diagnostics'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Encrypted backup'), 300);
      expect(find.text('Encrypted backup'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Google Play purchases'), 300);
      expect(find.text('Google Play purchases'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Public Privacy Policy'), 300);
      expect(find.text('https://patram.app/privacy'), findsOneWidget);
    },
  );
}

void _noop() {}

final class _SettingsRepository implements SettingsRepository {
  AppSettings value = AppSettings.defaults;

  @override
  Future<AppSettings> read() async => value;

  @override
  Future<void> save(AppSettings settings) async => value = settings;
}

final class _AuthenticationRepository
    implements DeviceAuthenticationRepository {
  final List<bool> requests = [];

  @override
  Future<bool> authenticate({required bool biometricOnly}) async {
    requests.add(biometricOnly);
    return true;
  }

  @override
  Future<DeviceSecurityCapability> capability() async {
    return const DeviceSecurityCapability(
      deviceAuthenticationAvailable: true,
      biometricsEnrolled: true,
    );
  }
}

final class _StorageRepository implements StorageRepository {
  var cleared = false;

  @override
  Future<void> clearCache({required Set<String> retainedPaths}) async {
    cleared = true;
  }

  @override
  Future<StorageUsage> measure() async {
    return const StorageUsage(
      cacheBytes: 1024,
      documentBytes: 2048,
      totalBytes: 4096,
    );
  }
}

final class _PackageInfoRepository implements PackageInfoRepository {
  const _PackageInfoRepository();

  @override
  Future<PatramPackageInfo> read() async {
    return const PatramPackageInfo(version: '1.0.0', buildNumber: '1');
  }
}

final class _EraseAllDataRepository implements EraseAllDataRepository {
  var calls = 0;

  @override
  Future<void> eraseAll() async {
    calls += 1;
  }
}

final class _FailingStorageRepository implements StorageRepository {
  const _FailingStorageRepository();

  @override
  Future<void> clearCache({required Set<String> retainedPaths}) async {}

  @override
  Future<StorageUsage> measure() {
    throw const FileSystemException('Storage unavailable.');
  }
}

final class _FailingPackageInfoRepository implements PackageInfoRepository {
  const _FailingPackageInfoRepository();

  @override
  Future<PatramPackageInfo> read() {
    throw StateError('Package information unavailable.');
  }
}
