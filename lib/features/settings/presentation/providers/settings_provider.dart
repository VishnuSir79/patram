import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:patram/core/security/secure_storage.dart';
import 'package:patram/features/document_session/domain/entities/session_page.dart';
import 'package:patram/features/document_session/presentation/providers/document_session_provider.dart';
import 'package:patram/features/library/presentation/providers/library_provider.dart';
import 'package:patram/features/ocr/presentation/providers/ocr_provider.dart';
import 'package:patram/features/pdf/presentation/providers/pdf_export_provider.dart';
import 'package:patram/features/settings/data/repositories/local_authentication_repository.dart';
import 'package:patram/features/settings/data/repositories/package_info_repository_impl.dart';
import 'package:patram/features/settings/data/repositories/platform_erase_all_data_repository.dart';
import 'package:patram/features/settings/data/repositories/platform_storage_repository.dart';
import 'package:patram/features/settings/data/repositories/shared_preferences_settings_repository.dart';
import 'package:patram/features/settings/domain/entities/app_settings.dart';
import 'package:patram/features/settings/domain/repositories/settings_repositories.dart';
import 'package:patram/features/settings/presentation/providers/settings_state.dart';
import 'package:patram/features/smart_id/presentation/providers/smart_id_provider.dart';
import 'package:patram/features/welcome/presentation/providers/onboarding_provider.dart';

final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  return SharedPreferencesSettingsRepository();
});

final deviceAuthenticationRepositoryProvider =
    Provider<DeviceAuthenticationRepository>((ref) {
      return LocalAuthenticationRepository();
    });

final storageRepositoryProvider = Provider<StorageRepository>((ref) {
  return const PlatformStorageRepository();
});

final packageInfoRepositoryProvider = Provider<PackageInfoRepository>((ref) {
  return const PackageInfoRepositoryImpl();
});

final eraseAllDataRepositoryProvider = Provider<EraseAllDataRepository>((ref) {
  return PlatformEraseAllDataRepository(ref.watch(secureStorageProvider));
});

final settingsControllerProvider =
    NotifierProvider<SettingsController, SettingsState>(SettingsController.new);

final appLockControllerProvider =
    NotifierProvider<AppLockController, AppLockState>(AppLockController.new);

final class SettingsController extends Notifier<SettingsState> {
  late final SettingsRepository _settingsRepository;
  late final DeviceAuthenticationRepository _authentication;
  late final StorageRepository _storage;
  late final PackageInfoRepository _packageInfo;
  late final EraseAllDataRepository _eraseAllData;

  @override
  SettingsState build() {
    _settingsRepository = ref.watch(settingsRepositoryProvider);
    _authentication = ref.watch(deviceAuthenticationRepositoryProvider);
    _storage = ref.watch(storageRepositoryProvider);
    _packageInfo = ref.watch(packageInfoRepositoryProvider);
    _eraseAllData = ref.watch(eraseAllDataRepositoryProvider);
    Future<void>.microtask(load);
    return const SettingsState.initial();
  }

  Future<void> load() async {
    state = state.copyWith(
      status: SettingsStatus.loading,
      clearFailure: true,
      revision: state.revision + 1,
    );
    try {
      final primary = await Future.wait<Object>([
        _settingsRepository.read(),
        _authentication.capability(),
      ]);
      state = state.copyWith(
        status: SettingsStatus.ready,
        settings: primary[0] as AppSettings,
        securityCapability: primary[1] as DeviceSecurityCapability,
        clearFailure: true,
        revision: state.revision + 1,
      );
      await Future.wait<void>([_loadStorageUsage(), _loadPackageInfo()]);
    } on Object {
      state = state.copyWith(
        status: SettingsStatus.failure,
        failureMessage: 'Settings could not be loaded.',
        revision: state.revision + 1,
      );
    }
  }

  Future<void> setAppearance(AppAppearance value) {
    return _save(state.settings.copyWith(appearance: value));
  }

  Future<void> setLanguage(AppLanguage value) {
    return _save(state.settings.copyWith(language: value));
  }

  Future<bool> setAppLock(bool enabled) async {
    if (state.isBusy || enabled == state.settings.appLockEnabled) {
      return true;
    }
    if (!state.securityCapability.deviceAuthenticationAvailable) {
      _failure('Set up a device screen lock before enabling App Lock.');
      return false;
    }
    state = state.copyWith(isBusy: true, clearFailure: true);
    try {
      final authenticated = await _authentication.authenticate(
        biometricOnly: state.settings.biometricOnly,
      );
      if (!authenticated) {
        _failure('Authentication was not completed.');
        return false;
      }
      await _save(
        state.settings.copyWith(appLockEnabled: enabled),
        preserveBusy: true,
      );
      ref.read(appLockControllerProvider.notifier).grantAccess();
      return true;
    } on Object {
      _failure('Device authentication is unavailable right now.');
      return false;
    }
  }

  Future<bool> setBiometricOnly(bool enabled) async {
    if (state.isBusy || enabled == state.settings.biometricOnly) {
      return true;
    }
    if (!state.securityCapability.biometricsEnrolled) {
      _failure(
        'Enroll a fingerprint or face unlock before enabling this option.',
      );
      return false;
    }
    state = state.copyWith(isBusy: true, clearFailure: true);
    try {
      final authenticated = await _authentication.authenticate(
        biometricOnly: enabled || state.settings.biometricOnly,
      );
      if (!authenticated) {
        _failure('Biometric authentication was not completed.');
        return false;
      }
      await _save(
        state.settings.copyWith(
          appLockEnabled: enabled || state.settings.appLockEnabled,
          biometricOnly: enabled,
        ),
        preserveBusy: true,
      );
      ref.read(appLockControllerProvider.notifier).grantAccess();
      return true;
    } on Object {
      _failure('Biometric authentication is unavailable right now.');
      return false;
    }
  }

  Future<void> refreshStorage() async {
    try {
      final usage = await _storage.measure();
      state = state.copyWith(
        storageUsage: usage,
        clearFailure: true,
        revision: state.revision + 1,
      );
    } on Object {
      _failure('Storage usage could not be measured.');
    }
  }

  Future<void> _loadStorageUsage() async {
    try {
      final usage = await _storage.measure();
      state = state.copyWith(storageUsage: usage, revision: state.revision + 1);
    } on Object {
      state = state.copyWith(
        failureMessage: 'Storage usage could not be measured.',
        revision: state.revision + 1,
      );
    }
  }

  Future<void> _loadPackageInfo() async {
    try {
      final info = await _packageInfo.read();
      state = state.copyWith(packageInfo: info, revision: state.revision + 1);
    } on Object {
      state = state.copyWith(
        failureMessage: 'Version information could not be loaded.',
        revision: state.revision + 1,
      );
    }
  }

  Future<void> clearCache() async {
    if (state.isBusy) {
      return;
    }
    state = state.copyWith(isBusy: true, clearFailure: true);
    try {
      final retained = <String>{};
      final scan = ref.read(scanSessionRepositoryProvider).readActive();
      if (scan != null) {
        for (final page in scan.pages) {
          _retainPage(retained, page);
        }
      }
      final smartId = ref.read(smartIdControllerProvider);
      final smartIdSession = smartId.session;
      if (smartIdSession != null) {
        for (final capture in smartIdSession.orderedCaptures) {
          _retainPage(retained, capture.page);
        }
      }
      final composition = smartId.composition;
      if (composition != null && composition.image.uri.isScheme('file')) {
        retained.add(composition.image.uri.toFilePath());
      }
      ref.read(sessionImageRepositoryProvider).clearCache();
      await _storage.clearCache(retainedPaths: retained);
      final usage = await _storage.measure();
      state = state.copyWith(
        isBusy: false,
        storageUsage: usage,
        clearFailure: true,
        revision: state.revision + 1,
      );
    } on Object {
      _failure('Cache could not be cleared safely.');
    }
  }

  Future<bool> eraseAllData() async {
    if (state.isBusy) {
      return false;
    }
    state = state.copyWith(isBusy: true, clearFailure: true);
    try {
      await _eraseAllData.eraseAll();
      ref.invalidate(fileLibraryRepositoryProvider);
      ref.invalidate(libraryRepositoryProvider);
      ref.invalidate(libraryControllerProvider);
      ref.invalidate(scanSessionRepositoryProvider);
      ref.invalidate(documentSessionControllerProvider);
      ref.invalidate(ocrResultRepositoryProvider);
      ref.invalidate(ocrControllerProvider);
      ref.invalidate(pdfExportControllerProvider);
      ref.invalidate(smartIdSessionRepositoryProvider);
      ref.invalidate(smartIdControllerProvider);
      ref.invalidate(onboardingControllerProvider);
      state = state.copyWith(
        settings: AppSettings.defaults,
        isBusy: false,
        storageUsage: StorageUsage.empty,
        clearFailure: true,
        revision: state.revision + 1,
      );
      return true;
    } on Object {
      _failure('All data could not be erased safely.');
      return false;
    }
  }

  Future<void> _save(AppSettings value, {bool preserveBusy = false}) async {
    if (!preserveBusy) {
      state = state.copyWith(isBusy: true, clearFailure: true);
    }
    try {
      await _settingsRepository.save(value);
      state = state.copyWith(
        status: SettingsStatus.ready,
        settings: value,
        isBusy: false,
        clearFailure: true,
        revision: state.revision + 1,
      );
    } on Object {
      _failure('The setting could not be saved.');
      rethrow;
    }
  }

  void _failure(String message) {
    state = state.copyWith(
      isBusy: false,
      failureMessage: message,
      revision: state.revision + 1,
    );
  }
}

final class AppLockController extends Notifier<AppLockState> {
  late final DeviceAuthenticationRepository _authentication;

  @override
  AppLockState build() {
    _authentication = ref.watch(deviceAuthenticationRepositoryProvider);
    return const AppLockState.initial();
  }

  void initialize({required bool enabled}) {
    if (state.initialized) {
      return;
    }
    state = AppLockState(
      status: enabled ? AppLockStatus.locked : AppLockStatus.unlocked,
      initialized: true,
      message: null,
    );
  }

  void lock() {
    if (!state.initialized || state.status == AppLockStatus.authenticating) {
      return;
    }
    state = const AppLockState(
      status: AppLockStatus.locked,
      initialized: true,
      message: null,
    );
  }

  void grantAccess() {
    state = const AppLockState(
      status: AppLockStatus.unlocked,
      initialized: true,
      message: null,
    );
  }

  Future<void> unlock({required bool biometricOnly}) async {
    if (state.status == AppLockStatus.authenticating) {
      return;
    }
    state = const AppLockState(
      status: AppLockStatus.authenticating,
      initialized: true,
      message: null,
    );
    try {
      final authenticated = await _authentication.authenticate(
        biometricOnly: biometricOnly,
      );
      state = AppLockState(
        status: authenticated ? AppLockStatus.unlocked : AppLockStatus.locked,
        initialized: true,
        message: authenticated ? null : 'Authentication was not completed.',
      );
    } on Object {
      state = const AppLockState(
        status: AppLockStatus.failure,
        initialized: true,
        message: 'Device authentication is unavailable right now.',
      );
    }
  }
}

void _retainPage(Set<String> retained, SessionPage page) {
  for (final image in [
    page.originalImage,
    ?page.processedImage,
    ?page.enhancementMetadata.outputImage,
  ]) {
    if (image.uri.isScheme('file')) {
      retained.add(image.uri.toFilePath());
    }
  }
}
