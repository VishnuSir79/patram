import 'package:local_auth/local_auth.dart';
import 'package:patram/features/settings/domain/entities/app_settings.dart';
import 'package:patram/features/settings/domain/repositories/settings_repositories.dart';

final class LocalAuthenticationRepository
    implements DeviceAuthenticationRepository {
  LocalAuthenticationRepository([LocalAuthentication? authentication])
    : _authentication = authentication ?? LocalAuthentication();

  final LocalAuthentication _authentication;

  @override
  Future<DeviceSecurityCapability> capability() async {
    final results = await Future.wait<bool>([
      _authentication.isDeviceSupported(),
      _authentication.canCheckBiometrics,
    ]);
    final enrolled = results[1]
        ? (await _authentication.getAvailableBiometrics()).isNotEmpty
        : false;
    return DeviceSecurityCapability(
      deviceAuthenticationAvailable: results[0],
      biometricsEnrolled: enrolled,
    );
  }

  @override
  Future<bool> authenticate({required bool biometricOnly}) {
    return _authentication.authenticate(
      localizedReason: 'Unlock your private Patram library',
      biometricOnly: biometricOnly,
      sensitiveTransaction: true,
      persistAcrossBackgrounding: true,
    );
  }
}
