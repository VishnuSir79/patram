import 'package:patram/features/settings/domain/entities/app_settings.dart';

abstract interface class SettingsRepository {
  Future<AppSettings> read();

  Future<void> save(AppSettings settings);
}

abstract interface class DeviceAuthenticationRepository {
  Future<DeviceSecurityCapability> capability();

  Future<bool> authenticate({required bool biometricOnly});
}

abstract interface class StorageRepository {
  Future<StorageUsage> measure();

  Future<void> clearCache({required Set<String> retainedPaths});
}

abstract interface class PackageInfoRepository {
  Future<PatramPackageInfo> read();
}

abstract interface class EraseAllDataRepository {
  Future<void> eraseAll();
}
