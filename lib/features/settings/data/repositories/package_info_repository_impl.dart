import 'package:package_info_plus/package_info_plus.dart';
import 'package:patram/features/settings/domain/entities/app_settings.dart';
import 'package:patram/features/settings/domain/repositories/settings_repositories.dart';

final class PackageInfoRepositoryImpl implements PackageInfoRepository {
  const PackageInfoRepositoryImpl();

  @override
  Future<PatramPackageInfo> read() async {
    final info = await PackageInfo.fromPlatform();
    return PatramPackageInfo(
      version: info.version,
      buildNumber: info.buildNumber,
    );
  }
}
