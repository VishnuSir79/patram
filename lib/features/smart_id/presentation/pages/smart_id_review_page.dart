import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:patram/app/theme/radius.dart';
import 'package:patram/app/theme/spacing.dart';
import 'package:patram/core/localization/patram_localizations.dart';
import 'package:patram/core/widgets/empty_state.dart';
import 'package:patram/core/widgets/patram_app_bar.dart';
import 'package:patram/core/widgets/patram_scaffold.dart';
import 'package:patram/core/widgets/primary_button.dart';
import 'package:patram/core/widgets/secondary_button.dart';
import 'package:patram/features/document_session/domain/repositories/session_image_repository.dart';
import 'package:patram/features/document_session/presentation/widgets/session_image_view.dart';
import 'package:patram/features/smart_id/domain/entities/smart_id_document.dart';
import 'package:patram/features/smart_id/domain/entities/smart_id_failure.dart';
import 'package:patram/features/smart_id/presentation/providers/smart_id_provider.dart';
import 'package:patram/features/smart_id/presentation/widgets/smart_id_enhancement_sheet.dart';
import 'package:patram/features/smart_id/presentation/widgets/smart_id_layout_controls.dart';
import 'package:patram/features/smart_id/presentation/widgets/smart_id_side_preview.dart';

/// Reviews independently retained ID sides before A4 composition.
class SmartIdReviewPage extends ConsumerWidget {
  /// Creates the review page.
  const SmartIdReviewPage({
    required this.onScanSide,
    required this.onRecrop,
    required this.onPreviewReady,
    this.onUpgrade,
    super.key,
  });

  /// Opens the existing scanner for front, back, or retake.
  final ValueChanged<SmartIdSide> onScanSide;

  /// Opens the shared manual crop editor after its preview is ready.
  final Future<void> Function(SmartIdSide side) onRecrop;

  /// Opens the generated A4 preview.
  final VoidCallback onPreviewReady;

  final VoidCallback? onUpgrade;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(smartIdControllerProvider);
    final controller = ref.read(smartIdControllerProvider.notifier);
    final session = state.session;
    if (session == null || session.front == null) {
      return PatramScaffold(
        appBar: PatramAppBar(
          title: context.patramText(
            english: 'Smart ID Review',
            hindi: 'स्मार्ट आईडी की समीक्षा',
          ),
        ),
        body: EmptyState(
          icon: Icons.badge_outlined,
          title: context.patramText(
            english: 'Front side needed',
            hindi: 'सामने का भाग आवश्यक है',
          ),
          message: context.patramText(
            english: 'Scan the front of the selected ID to continue.',
            hindi: 'जारी रखने के लिए चुनी हुई आईडी का सामने का भाग स्कैन करें।',
          ),
          action: PrimaryButton(
            label: context.patramText(
              english: 'Scan Front',
              hindi: 'सामने का भाग स्कैन करें',
            ),
            icon: Icons.document_scanner_outlined,
            onPressed: () => onScanSide(SmartIdSide.front),
          ),
        ),
      );
    }
    final selected = state.selectedCapture ?? session.front!;
    final selectedLabel = selected.side == SmartIdSide.front
        ? context.patramText(english: 'front', hindi: 'सामने')
        : context.patramText(english: 'back', hindi: 'पीछे');
    return PatramScaffold(
      appBar: PatramAppBar(title: session.specification.label),
      constrainBody: false,
      contentPadding: const EdgeInsets.all(AppSpacing.none),
      bottomNavigationBar: _ReviewBottomBar(
        supportsBack: session.specification.supportsBack,
        hasBack: session.back != null,
        isBusy: state.isBusy,
        onScanBack: () => onScanSide(SmartIdSide.back),
        onPreview: () async {
          final ready = await controller.compose();
          if (ready && context.mounted) {
            onPreviewReady();
          }
        },
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          AppSpacing.xxl,
        ),
        children: [
          if (state.failure case final failure?) ...[
            _SmartIdFailureNotice(
              failure: failure,
              onDismiss: controller.clearFailure,
              onUpgrade: onUpgrade,
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          Semantics(
            liveRegion: true,
            child: Text(
              selected.side == SmartIdSide.front
                  ? context.patramText(
                      english: 'Front side selected',
                      hindi: 'सामने का भाग चुना गया',
                    )
                  : context.patramText(
                      english: 'Back side selected',
                      hindi: 'पीछे का भाग चुना गया',
                    ),
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          SizedBox(
            height: MediaQuery.sizeOf(context).height * 0.32,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerLowest,
                borderRadius: BorderRadius.circular(AppRadius.panel),
                border: Border.all(
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.panel),
                child: SessionImageView(
                  image: selected.page.currentPreviewImage,
                  variant: SessionImageVariant.preview,
                  quarterTurns: selected.page.rotationMetadata.quarterTurns,
                  semanticLabel: context.patramText(
                    english: 'Large preview of ID $selectedLabel side',
                    hindi: 'आईडी के $selectedLabel भाग का बड़ा पूर्वावलोकन',
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          SizedBox(
            height: AppSpacing.hero * 1.45,
            child: Row(
              children: [
                Expanded(
                  child: SmartIdSidePreview(
                    capture: session.front!,
                    selected: selected.side == SmartIdSide.front,
                    onSelected: () => controller.selectSide(SmartIdSide.front),
                  ),
                ),
                if (session.back case final back?) ...[
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: SmartIdSidePreview(
                      capture: back,
                      selected: selected.side == SmartIdSide.back,
                      onSelected: () => controller.selectSide(SmartIdSide.back),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              SecondaryButton(
                label: context.patramText(
                  english: 'Recrop',
                  hindi: 'फिर से क्रॉप करें',
                ),
                semanticLabel: context.patramText(
                  english: 'Recrop ID $selectedLabel side',
                  hindi: 'आईडी के $selectedLabel भाग को फिर से क्रॉप करें',
                ),
                icon: Icons.crop_rounded,
                expand: false,
                onPressed: state.isBusy ? null : () => onRecrop(selected.side),
              ),
              SecondaryButton(
                label: context.patramText(
                  english: 'Retake',
                  hindi: 'फिर से लें',
                ),
                semanticLabel: context.patramText(
                  english: 'Retake ID $selectedLabel side',
                  hindi: 'आईडी का $selectedLabel भाग फिर से लें',
                ),
                icon: Icons.refresh_rounded,
                expand: false,
                onPressed: state.isBusy
                    ? null
                    : () => onScanSide(selected.side),
              ),
              SecondaryButton(
                label: context.patramText(
                  english: 'Enhance',
                  hindi: 'बेहतर बनाएँ',
                ),
                semanticLabel: context.patramText(
                  english: 'Enhance ID $selectedLabel side',
                  hindi: 'आईडी के $selectedLabel भाग को बेहतर बनाएँ',
                ),
                icon: Icons.auto_fix_high_outlined,
                expand: false,
                onPressed: state.isBusy
                    ? null
                    : () => _showEnhancement(context),
              ),
              SecondaryButton(
                label: context.patramText(english: 'Rotate', hindi: 'घुमाएँ'),
                semanticLabel: context.patramText(
                  english: 'Rotate ID $selectedLabel side clockwise',
                  hindi: 'आईडी के $selectedLabel भाग को दाईं ओर घुमाएँ',
                ),
                icon: Icons.rotate_right_rounded,
                expand: false,
                onPressed: state.isBusy ? null : controller.rotateSelectedSide,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          SmartIdLayoutControls(
            orientation: session.orientation,
            marginMillimeters: session.marginMillimeters,
            enabled: !state.isBusy,
            onOrientationChanged: controller.setOrientation,
            onMarginChanged: controller.setMargin,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            context.patramText(
              english:
                  'Images remain separate until you preview the A4 layout. The original capture is always retained.',
              hindi:
                  'A4 लेआउट का पूर्वावलोकन बनने तक छवियाँ अलग रहती हैं। मूल कैप्चर हमेशा सुरक्षित रखा जाता है।',
            ),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  void _showEnhancement(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: BoxConstraints(
        maxWidth: AppSpacing.maxContentWidth,
        maxHeight: MediaQuery.sizeOf(context).height,
      ),
      builder: (context) => const FractionallySizedBox(
        heightFactor: 0.92,
        child: SmartIdEnhancementSheet(),
      ),
    );
  }
}

class _ReviewBottomBar extends StatelessWidget {
  const _ReviewBottomBar({
    required this.supportsBack,
    required this.hasBack,
    required this.isBusy,
    required this.onScanBack,
    required this.onPreview,
  });

  final bool supportsBack;
  final bool hasBack;
  final bool isBusy;
  final VoidCallback onScanBack;
  final VoidCallback onPreview;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.surface,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Wrap(
            alignment: WrapAlignment.end,
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              if (supportsBack && !hasBack)
                SecondaryButton(
                  label: context.patramText(
                    english: 'Scan Back (Optional)',
                    hindi: 'पीछे का भाग स्कैन करें (वैकल्पिक)',
                  ),
                  icon: Icons.add_card_outlined,
                  expand: false,
                  onPressed: isBusy ? null : onScanBack,
                ),
              PrimaryButton(
                label: context.patramText(
                  english: 'Preview A4',
                  hindi: 'A4 पूर्वावलोकन',
                ),
                icon: Icons.preview_outlined,
                expand: false,
                isLoading: isBusy,
                loadingSemanticLabel: context.patramText(
                  english: 'Preparing A4 preview',
                  hindi: 'A4 पूर्वावलोकन तैयार हो रहा है',
                ),
                onPressed: onPreview,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SmartIdFailureNotice extends StatelessWidget {
  const _SmartIdFailureNotice({
    required this.failure,
    required this.onDismiss,
    required this.onUpgrade,
  });

  final SmartIdFailure failure;
  final VoidCallback onDismiss;
  final VoidCallback? onUpgrade;

  @override
  Widget build(BuildContext context) {
    final message = switch (failure.kind) {
      SmartIdFailureKind.trialEnded => context.patramText(
        english:
            'Your free Smart Card trial has ended. Upgrade to Patram Premium for unlimited Smart Card generation.',
        hindi:
            'आपका मुफ़्त स्मार्ट कार्ड ट्रायल समाप्त हो गया है। असीमित स्मार्ट कार्ड जनरेशन के लिए पत्रम् प्रीमियम में अपग्रेड करें।',
      ),
      SmartIdFailureKind.imageUnavailable => context.patramText(
        english: 'The selected ID image is temporarily unavailable.',
        hindi: 'चुनी हुई आईडी छवि अभी उपलब्ध नहीं है।',
      ),
      SmartIdFailureKind.cropFailed => context.patramText(
        english:
            'Patram could not apply that crop. Your original is unchanged.',
        hindi: 'पत्रम् यह क्रॉप लागू नहीं कर सका। आपकी मूल छवि बदली नहीं है।',
      ),
      SmartIdFailureKind.enhancementFailed => context.patramText(
        english:
            'Patram could not apply that filter. Your current image is unchanged.',
        hindi:
            'पत्रम् यह फ़िल्टर लागू नहीं कर सका। आपकी मौजूदा छवि बदली नहीं है।',
      ),
      SmartIdFailureKind.compositionFailed => context.patramText(
        english:
            'Patram could not prepare the A4 preview. Your ID sides are safe.',
        hindi:
            'पत्रम् A4 पूर्वावलोकन तैयार नहीं कर सका। आपकी आईडी की छवियाँ सुरक्षित हैं।',
      ),
      _ => context.patramText(
        english: 'Patram could not complete that Smart ID action.',
        hindi: 'पत्रम् यह स्मार्ट आईडी कार्य पूरा नहीं कर सका।',
      ),
    };
    return Semantics(
      liveRegion: true,
      child: Material(
        color: Theme.of(context).colorScheme.errorContainer,
        borderRadius: BorderRadius.circular(AppRadius.control),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            AppSpacing.md,
            AppSpacing.xs,
            AppSpacing.xs,
            AppSpacing.xs,
          ),
          child: Row(
            children: [
              Expanded(child: Text(message)),
              if (failure.kind == SmartIdFailureKind.trialEnded &&
                  onUpgrade != null)
                TextButton(
                  onPressed: onUpgrade,
                  child: Text(
                    context.patramText(
                      english: 'Upgrade',
                      hindi: 'अपग्रेड करें',
                    ),
                  ),
                ),
              IconButton(
                tooltip: context.patramText(
                  english: 'Dismiss message',
                  hindi: 'संदेश बंद करें',
                ),
                onPressed: onDismiss,
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
