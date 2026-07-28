import 'package:patram/features/settings/domain/entities/app_settings.dart';
import 'package:patram/features/settings/domain/repositories/settings_repositories.dart';
import 'package:shared_preferences/shared_preferences.dart';

final class SharedPreferencesSettingsRepository implements SettingsRepository {
  SharedPreferencesSettingsRepository([SharedPreferencesAsync? preferences])
    : _preferences = preferences ?? SharedPreferencesAsync();

  static const _appearanceKey = 'settings.appearance';
  static const _languageKey = 'settings.language';
  static const _appLockKey = 'settings.app_lock';
  static const _biometricKey = 'settings.biometric_only';

  final SharedPreferencesAsync _preferences;

  @override
  Future<AppSettings> read() async {
    final values = await Future.wait<Object?>([
      _preferences.getString(_appearanceKey),
      _preferences.getString(_languageKey),
      _preferences.getBool(_appLockKey),
      _preferences.getBool(_biometricKey),
    ]);
    final lock = values[2] as bool? ?? false;
    return AppSettings(
      appearance:
          AppAppearance.values
              .where((value) => value.name == values[0])
              .firstOrNull ??
          AppAppearance.system,
      language:
          AppLanguage.values
              .where((value) => value.name == values[1])
              .firstOrNull ??
          AppLanguage.english,
      appLockEnabled: lock,
      biometricOnly: lock && (values[3] as bool? ?? false),
    );
  }

  @override
  Future<void> save(AppSettings settings) {
    return Future.wait<void>([
      _preferences.setString(_appearanceKey, settings.appearance.name),
      _preferences.setString(_languageKey, settings.language.name),
      _preferences.setBool(_appLockKey, settings.appLockEnabled),
      _preferences.setBool(_biometricKey, settings.biometricOnly),
    ]);
  }
}
