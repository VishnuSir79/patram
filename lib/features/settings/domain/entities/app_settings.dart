enum AppAppearance { system, light, dark }

enum AppLanguage { english, hindi }

final class AppSettings {
  const AppSettings({
    required this.appearance,
    required this.language,
    required this.appLockEnabled,
    required this.biometricOnly,
  }) : assert(!biometricOnly || appLockEnabled);

  static const defaults = AppSettings(
    appearance: AppAppearance.system,
    language: AppLanguage.english,
    appLockEnabled: false,
    biometricOnly: false,
  );

  final AppAppearance appearance;
  final AppLanguage language;
  final bool appLockEnabled;
  final bool biometricOnly;

  AppSettings copyWith({
    AppAppearance? appearance,
    AppLanguage? language,
    bool? appLockEnabled,
    bool? biometricOnly,
  }) {
    final lock = appLockEnabled ?? this.appLockEnabled;
    return AppSettings(
      appearance: appearance ?? this.appearance,
      language: language ?? this.language,
      appLockEnabled: lock,
      biometricOnly: lock ? biometricOnly ?? this.biometricOnly : false,
    );
  }
}

final class DeviceSecurityCapability {
  const DeviceSecurityCapability({
    required this.deviceAuthenticationAvailable,
    required this.biometricsEnrolled,
  });

  final bool deviceAuthenticationAvailable;
  final bool biometricsEnrolled;
}

final class StorageUsage {
  const StorageUsage({
    required this.cacheBytes,
    required this.documentBytes,
    required this.totalBytes,
  });

  static const empty = StorageUsage(
    cacheBytes: 0,
    documentBytes: 0,
    totalBytes: 0,
  );

  final int cacheBytes;
  final int documentBytes;
  final int totalBytes;
}

final class PatramPackageInfo {
  const PatramPackageInfo({required this.version, required this.buildNumber});

  static const unknown = PatramPackageInfo(version: '—', buildNumber: '—');

  final String version;
  final String buildNumber;
}
