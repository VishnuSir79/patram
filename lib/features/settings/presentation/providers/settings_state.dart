import 'package:patram/features/settings/domain/entities/app_settings.dart';

enum SettingsStatus { loading, ready, failure }

final class SettingsState {
  const SettingsState({
    required this.status,
    required this.settings,
    required this.securityCapability,
    required this.storageUsage,
    required this.packageInfo,
    required this.isBusy,
    required this.failureMessage,
    required this.revision,
  });

  const SettingsState.initial()
    : status = SettingsStatus.loading,
      settings = AppSettings.defaults,
      securityCapability = const DeviceSecurityCapability(
        deviceAuthenticationAvailable: false,
        biometricsEnrolled: false,
      ),
      storageUsage = StorageUsage.empty,
      packageInfo = PatramPackageInfo.unknown,
      isBusy = false,
      failureMessage = null,
      revision = 0;

  final SettingsStatus status;
  final AppSettings settings;
  final DeviceSecurityCapability securityCapability;
  final StorageUsage storageUsage;
  final PatramPackageInfo packageInfo;
  final bool isBusy;
  final String? failureMessage;
  final int revision;

  SettingsState copyWith({
    SettingsStatus? status,
    AppSettings? settings,
    DeviceSecurityCapability? securityCapability,
    StorageUsage? storageUsage,
    PatramPackageInfo? packageInfo,
    bool? isBusy,
    String? failureMessage,
    bool clearFailure = false,
    int? revision,
  }) {
    return SettingsState(
      status: status ?? this.status,
      settings: settings ?? this.settings,
      securityCapability: securityCapability ?? this.securityCapability,
      storageUsage: storageUsage ?? this.storageUsage,
      packageInfo: packageInfo ?? this.packageInfo,
      isBusy: isBusy ?? this.isBusy,
      failureMessage: clearFailure
          ? null
          : failureMessage ?? this.failureMessage,
      revision: revision ?? this.revision,
    );
  }
}

enum AppLockStatus { unlocked, locked, authenticating, failure }

final class AppLockState {
  const AppLockState({
    required this.status,
    required this.initialized,
    required this.message,
  });

  const AppLockState.initial()
    : status = AppLockStatus.unlocked,
      initialized = false,
      message = null;

  final AppLockStatus status;
  final bool initialized;
  final String? message;
}
