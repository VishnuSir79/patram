import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patram/features/welcome/domain/repositories/onboarding_repository.dart';
import 'package:patram/features/welcome/presentation/pages/privacy_onboarding_page.dart';
import 'package:patram/features/welcome/presentation/pages/welcome_page.dart';
import 'package:patram/features/welcome/presentation/providers/onboarding_provider.dart';

void main() {
  testWidgets('welcome continues only when onboarding is required', (
    tester,
  ) async {
    var continued = false;
    final repository = _OnboardingRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [onboardingRepositoryProvider.overrideWithValue(repository)],
        child: MaterialApp(
          home: WelcomePage(
            onContinue: () => continued = true,
            onCompleted: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Patram'), findsOneWidget);
    expect(find.text('Every Document Has A Story.'), findsOneWidget);
    expect(
      find.textContaining('private, searchable digital documents'),
      findsOneWidget,
    );

    await tester.tap(find.text('Continue'));
    expect(continued, isTrue);
    expect(repository.completed, isFalse);
  });

  testWidgets('privacy acceptance is persisted before continuing', (
    tester,
  ) async {
    var accepted = false;
    var backupOpened = false;
    final repository = _OnboardingRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [onboardingRepositoryProvider.overrideWithValue(repository)],
        child: MaterialApp(
          home: PrivacyOnboardingPage(
            onAccepted: () => accepted = true,
            onEncryptedBackup: () => backupOpened = true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Encrypted on this device'), findsOneWidget);
    expect(find.text('Local by default'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Limited OCR diagnostics'), 300);
    expect(find.text('Limited OCR diagnostics'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Backup is your choice'), 300);
    expect(find.text('Backup is your choice'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('For people aged 13 and over'),
      300,
    );
    expect(find.text('For people aged 13 and over'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Create or Restore Encrypted Backup'),
      300,
    );
    await tester.tap(find.text('Create or Restore Encrypted Backup'));
    expect(backupOpened, isTrue);
    await tester.scrollUntilVisible(find.text('Accept and Continue'), 300);
    await tester.tap(find.text('Accept and Continue'));
    await tester.pumpAndSettle();

    expect(repository.completed, isTrue);
    expect(accepted, isTrue);
  });
}

final class _OnboardingRepository implements OnboardingRepository {
  var completed = false;

  @override
  Future<void> complete() async {
    completed = true;
  }

  @override
  Future<bool> isComplete() async => completed;
}
