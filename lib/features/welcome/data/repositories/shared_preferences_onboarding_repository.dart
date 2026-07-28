import 'package:patram/features/welcome/domain/repositories/onboarding_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

final class SharedPreferencesOnboardingRepository
    implements OnboardingRepository {
  SharedPreferencesOnboardingRepository([SharedPreferencesAsync? preferences])
    : _preferences = preferences ?? SharedPreferencesAsync();

  static const _completeKey = 'onboarding.complete.v1';

  final SharedPreferencesAsync _preferences;

  @override
  Future<void> complete() => _preferences.setBool(_completeKey, true);

  @override
  Future<bool> isComplete() async {
    return await _preferences.getBool(_completeKey) ?? false;
  }
}
