import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:patram/app/theme/spacing.dart';
import 'package:patram/core/localization/patram_localizations.dart';
import 'package:patram/core/widgets/loading_view.dart';
import 'package:patram/core/widgets/patram_scaffold.dart';
import 'package:patram/core/widgets/primary_button.dart';
import 'package:patram/features/welcome/presentation/providers/onboarding_provider.dart';

final class WelcomePage extends ConsumerWidget {
  const WelcomePage({
    required this.onContinue,
    required this.onCompleted,
    super.key,
  });

  final VoidCallback onContinue;
  final VoidCallback onCompleted;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final onboarding = ref.watch(onboardingControllerProvider);
    final status = onboarding.value;
    if (status == OnboardingStatus.complete) {
      WidgetsBinding.instance.addPostFrameCallback((_) => onCompleted());
    }
    if (onboarding.isLoading || status == OnboardingStatus.complete) {
      return LoadingView(
        message: context.patramText(
          english: 'Opening Patram…',
          hindi: 'Patram खोला जा रहा है…',
        ),
      );
    }
    return PatramScaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.xxl),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Image.asset(
                    'assets/brand/patram_app_icon.png',
                    width: 88,
                    height: 88,
                    semanticLabel: context.patramText(
                      english: 'Patram logo',
                      hindi: 'पत्रम् लोगो',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  Text(
                    context.patramText(english: 'Patram', hindi: 'पत्रम्'),
                    style: Theme.of(context).textTheme.displaySmall,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    context.patramText(
                      english: 'Every Document Has A Story.',
                      hindi: 'हर दस्तावेज़ की अपनी कहानी है।',
                    ),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    context.patramText(
                      english:
                          'Turn physical documents into private, searchable digital documents you control.',
                      hindi:
                          'भौतिक दस्तावेज़ों को निजी, खोजने योग्य डिजिटल दस्तावेज़ों में बदलें जिनका नियंत्रण आपके पास हो।',
                    ),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                  const SizedBox(height: AppSpacing.xxl),
                  PrimaryButton(
                    label: context.patramText(
                      english: 'Continue',
                      hindi: 'जारी रखें',
                    ),
                    icon: Icons.arrow_forward_rounded,
                    onPressed: status == OnboardingStatus.failure
                        ? () => ref.invalidate(onboardingControllerProvider)
                        : onContinue,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
