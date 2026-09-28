import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patram/app/app.dart';
import 'package:patram/features/library/domain/entities/library_document.dart';
import 'package:patram/features/library/domain/repositories/library_repository.dart';
import 'package:patram/features/library/presentation/providers/library_provider.dart';
import 'package:patram/features/settings/domain/entities/app_settings.dart';
import 'package:patram/features/settings/domain/repositories/settings_repositories.dart';
import 'package:patram/features/settings/presentation/providers/settings_provider.dart';
import 'package:patram/features/welcome/domain/repositories/onboarding_repository.dart';
import 'package:patram/features/welcome/presentation/providers/onboarding_provider.dart';

void main() {
  testWidgets('opens the empty library as the initial route', (tester) async {
    await tester.pumpWidget(_testApp());
    await tester.pumpAndSettle();

    expect(find.text('Patram'), findsOneWidget);
    expect(find.text('Search your documents'), findsOneWidget);
    expect(find.text('No documents yet'), findsOneWidget);
    expect(find.text('Scan Document'), findsOneWidget);
    expect(find.byIcon(Icons.settings_outlined), findsOneWidget);
  });

  testWidgets('search action focuses the library search field', (tester) async {
    await tester.pumpWidget(_testApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Search documents'));
    await tester.pump();

    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.focusNode?.hasFocus, isTrue);
  });

  testWidgets('settings and privacy preserve the native back stack', (
    tester,
  ) async {
    await tester.pumpWidget(_testApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Appearance'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Privacy Policy'), 300);
    await tester.tap(find.text('Privacy Policy'));
    await tester.pumpAndSettle();
    expect(find.text('Your documents stay yours'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Settings'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('No documents yet'), findsOneWidget);
  });

  testWidgets('Smart ID selection returns to the library with system back', (
    tester,
  ) async {
    await tester.pumpWidget(_testApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Smart ID Mode'));
    await tester.pumpAndSettle();
    expect(find.text('Choose ID type'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('No documents yet'), findsOneWidget);
  });

  testWidgets(
    'library and settings adapt to rotation, dark mode, and 200% text',
    (tester) async {
      tester.view.devicePixelRatio = 2;
      tester.view.physicalSize = const Size(800, 1600);
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(() {
        tester.view.resetDevicePixelRatio();
        tester.view.resetPhysicalSize();
        tester.platformDispatcher.clearPlatformBrightnessTestValue();
        tester.platformDispatcher.clearTextScaleFactorTestValue();
      });

      await tester.pumpWidget(_testApp());
      await tester.pumpAndSettle();
      expect(
        Theme.of(tester.element(find.text('No documents yet'))).brightness,
        Brightness.dark,
      );
      expect(tester.takeException(), isNull);

      tester.view.physicalSize = const Size(1600, 800);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      expect(find.text('Appearance'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}

Widget _testApp() {
  return ProviderScope(
    overrides: [
      libraryRepositoryProvider.overrideWithValue(_EmptyLibraryRepository()),
      settingsRepositoryProvider.overrideWithValue(_MemorySettingsRepository()),
      deviceAuthenticationRepositoryProvider.overrideWithValue(
        const _TestAuthenticationRepository(),
      ),
      storageRepositoryProvider.overrideWithValue(
        const _TestStorageRepository(),
      ),
      packageInfoRepositoryProvider.overrideWithValue(
        const _TestPackageInfoRepository(),
      ),
      onboardingRepositoryProvider.overrideWithValue(
        const _CompleteOnboardingRepository(),
      ),
    ],
    child: const PatramApp(),
  );
}

final class _CompleteOnboardingRepository implements OnboardingRepository {
  const _CompleteOnboardingRepository();

  @override
  Future<void> complete() async {}

  @override
  Future<bool> isComplete() async => true;
}

final class _EmptyLibraryRepository implements LibraryRepository {
  @override
  Future<List<LibraryDocument>> readAll() async => const [];

  @override
  Future<LibraryDocument> create(LibraryDocumentDraft draft) {
    throw UnimplementedError();
  }

  @override
  Future<LibraryDocument> save(LibraryDocumentDraft draft) {
    throw UnimplementedError();
  }

  @override
  Future<void> delete(String documentId) {
    throw UnimplementedError();
  }

  @override
  Future<LibraryDocument> duplicate(
    String documentId,
    String duplicateId,
    DateTime createdAt,
  ) {
    throw UnimplementedError();
  }

  @override
  Future<LibraryDocument> markOpened(String documentId, DateTime openedAt) {
    throw UnimplementedError();
  }

  @override
  Future<LibraryDocument> rename(
    String documentId,
    String title,
    DateTime changedAt,
  ) {
    throw UnimplementedError();
  }

  @override
  Future<LibraryDocument> setFavorite(
    String documentId,
    bool isFavorite,
    DateTime changedAt,
  ) {
    throw UnimplementedError();
  }
}

final class _MemorySettingsRepository implements SettingsRepository {
  AppSettings value = AppSettings.defaults;

  @override
  Future<AppSettings> read() async => value;

  @override
  Future<void> save(AppSettings settings) async => value = settings;
}

final class _TestAuthenticationRepository
    implements DeviceAuthenticationRepository {
  const _TestAuthenticationRepository();

  @override
  Future<bool> authenticate({required bool biometricOnly}) async => true;

  @override
  Future<DeviceSecurityCapability> capability() async {
    return const DeviceSecurityCapability(
      deviceAuthenticationAvailable: true,
      biometricsEnrolled: true,
    );
  }
}

final class _TestStorageRepository implements StorageRepository {
  const _TestStorageRepository();

  @override
  Future<void> clearCache({required Set<String> retainedPaths}) async {}

  @override
  Future<StorageUsage> measure() async => StorageUsage.empty;
}

final class _TestPackageInfoRepository implements PackageInfoRepository {
  const _TestPackageInfoRepository();

  @override
  Future<PatramPackageInfo> read() async => PatramPackageInfo.unknown;
}
