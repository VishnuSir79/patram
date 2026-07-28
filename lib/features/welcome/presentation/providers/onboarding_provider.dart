import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:patram/features/welcome/data/repositories/shared_preferences_onboarding_repository.dart';
import 'package:patram/features/welcome/domain/repositories/onboarding_repository.dart';

enum OnboardingStatus { loading, required, complete, failure }

final onboardingRepositoryProvider = Provider<OnboardingRepository>((ref) {
  return SharedPreferencesOnboardingRepository();
});

final onboardingControllerProvider =
    AsyncNotifierProvider<OnboardingController, OnboardingStatus>(
      OnboardingController.new,
    );

final class OnboardingController extends AsyncNotifier<OnboardingStatus> {
  late final OnboardingRepository _repository;

  @override
  Future<OnboardingStatus> build() async {
    _repository = ref.watch(onboardingRepositoryProvider);
    try {
      return await _repository.isComplete()
          ? OnboardingStatus.complete
          : OnboardingStatus.required;
    } on Object {
      return OnboardingStatus.failure;
    }
  }

  Future<bool> acceptPrivacy() async {
    state = const AsyncLoading();
    try {
      await _repository.complete();
      state = const AsyncData(OnboardingStatus.complete);
      return true;
    } on Object {
      state = const AsyncData(OnboardingStatus.failure);
      return false;
    }
  }
}
