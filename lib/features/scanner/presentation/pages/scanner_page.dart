import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:patram/app/theme/radius.dart';
import 'package:patram/app/theme/spacing.dart';
import 'package:patram/core/diagnostics/pipeline_timing.dart';
import 'package:patram/core/localization/patram_localizations.dart';
import 'package:patram/core/widgets/empty_state.dart';
import 'package:patram/core/widgets/error_view.dart';
import 'package:patram/core/widgets/loading_view.dart';
import 'package:patram/core/widgets/patram_app_bar.dart';
import 'package:patram/core/widgets/patram_scaffold.dart';
import 'package:patram/core/widgets/primary_button.dart';
import 'package:patram/core/widgets/secondary_button.dart';
import 'package:patram/features/scanner/domain/entities/document_detection.dart';
import 'package:patram/features/scanner/domain/entities/prepared_page.dart';
import 'package:patram/features/scanner/domain/entities/scanner_controls.dart';
import 'package:patram/features/scanner/domain/entities/scanner_failure.dart';
import 'package:patram/features/scanner/presentation/providers/scanner_provider.dart';
import 'package:patram/features/scanner/presentation/providers/scanner_state.dart';
import 'package:patram/features/scanner/presentation/widgets/document_crop_editor.dart';
import 'package:patram/features/scanner/presentation/widgets/document_detection_overlay.dart';
import 'package:patram/features/scanner/presentation/widgets/scanner_controls.dart';
import 'package:patram/features/scanner/presentation/widgets/scanner_preview_surface.dart';

/// User-facing multi-page document scanner and crop workflow.
class ScannerPage extends ConsumerStatefulWidget {
  /// Creates the scanner page.
  const ScannerPage({required this.onSessionReady, super.key});

  /// Hands scanner-approved pages to the document-session boundary.
  final Future<void> Function(List<PreparedPage> pages) onSessionReady;

  @override
  ConsumerState<ScannerPage> createState() => _ScannerPageState();
}

class _ScannerPageState extends ConsumerState<ScannerPage> {
  late final AppLifecycleListener _lifecycleListener;

  @override
  void initState() {
    super.initState();
    _lifecycleListener = AppLifecycleListener(
      onStateChange: (state) {
        unawaited(
          ref
              .read(scannerControllerProvider.notifier)
              .handleLifecycleState(state),
        );
      },
    );
  }

  @override
  void dispose() {
    _lifecycleListener.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(
      scannerControllerProvider.select((state) => state.status),
    );
    ref.listen<ScannerState>(scannerControllerProvider, (previous, next) {
      if (previous?.status != ScannerStatus.completed &&
          next.status == ScannerStatus.completed) {
        unawaited(() async {
          await PipelineTiming.measure<void>(
            'scanner.session.handoff_callback',
            () => widget.onSessionReady(next.batch.pages),
            pageCount: next.batch.pages.length,
          );
          await ref.read(scannerControllerProvider.notifier).clearRecovery();
        }());
      }
    });

    final title =
        status == ScannerStatus.reviewingCrop ||
            status == ScannerStatus.confirmingCrop
        ? context.patramText(
            english: 'Adjust Page',
            hindi: 'पृष्ठ समायोजित करें',
          )
        : context.patramText(
            english: 'Scan Document',
            hindi: 'दस्तावेज़ स्कैन करें',
          );

    return PatramScaffold(
      appBar: PatramAppBar(title: title),
      constrainBody: false,
      contentPadding: const EdgeInsets.all(AppSpacing.none),
      body: switch (status) {
        ScannerStatus.initializing => LoadingView(
          message: context.patramText(
            english: 'Starting camera',
            hindi: 'कैमरा शुरू हो रहा है',
          ),
        ),
        ScannerStatus.suspended => LoadingView(
          message: context.patramText(
            english: 'Restoring camera',
            hindi: 'कैमरा फिर से शुरू हो रहा है',
          ),
        ),
        ScannerStatus.importing => LoadingView(
          message: context.patramText(
            english: 'Opening photo picker',
            hindi: 'फ़ोटो चयन खुल रहा है',
          ),
        ),
        ScannerStatus.processing => LoadingView(
          message: context.patramText(
            english: 'Finding page edges',
            hindi: 'पृष्ठ के किनारे खोजे जा रहे हैं',
          ),
        ),
        ScannerStatus.completed => LoadingView(
          message: context.patramText(
            english: 'Preparing pages',
            hindi: 'पृष्ठ तैयार किए जा रहे हैं',
          ),
        ),
        ScannerStatus.error => const _ScannerBlockingErrorBody(),
        ScannerStatus.reviewingCrop ||
        ScannerStatus.confirmingCrop => const _CropReviewView(),
        ScannerStatus.pageLimitReached => const _ScannerPageLimitBody(),
        ScannerStatus.ready ||
        ScannerStatus.capturing => const _ScannerCameraView(),
      },
    );
  }
}

class _ScannerCameraView extends ConsumerWidget {
  const _ScannerCameraView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(
      scannerControllerProvider.select(
        (state) => (
          status: state.status,
          session: state.session,
          batch: state.batch,
          focusPoint: state.focusPoint,
          failure: state.failure,
        ),
      ),
    );
    final cameraController = ref.watch(scannerPreviewControllerProvider);
    final scannerController = ref.read(scannerControllerProvider.notifier);
    final session = view.session;
    if (cameraController == null ||
        !cameraController.value.isInitialized ||
        session == null) {
      return LoadingView(
        message: context.patramText(
          english: 'Starting camera',
          hindi: 'कैमरा शुरू हो रहा है',
        ),
      );
    }

    final controlsEnabled =
        view.status == ScannerStatus.ready && view.batch.canAddPage;
    return Stack(
      fit: StackFit.expand,
      children: [
        ScannerPreviewSurface(
          controller: cameraController,
          focusPoint: view.focusPoint,
          onFocus: controlsEnabled ? scannerController.focusAt : null,
          onZoomStart: controlsEnabled
              ? scannerController.beginZoomGesture
              : null,
          onZoomUpdate: controlsEnabled
              ? scannerController.updateZoomGesture
              : null,
          onZoomEnd: controlsEnabled ? scannerController.endZoomGesture : null,
        ),
        Positioned.fill(
          child: _LiveDetectionGuide(controller: cameraController),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: Center(child: const _LiveAutoCaptureCountdown()),
          ),
        ),
        PositionedDirectional(
          top: AppSpacing.md,
          start: AppSpacing.md,
          end: AppSpacing.md,
          child: Stack(
            alignment: Alignment.topCenter,
            children: [
              const _LiveDetectionConfidence(),
              Align(
                alignment: AlignmentDirectional.topStart,
                child: ScannerControlButton(
                  icon: session.flashMode == ScannerFlashMode.torch
                      ? Icons.flash_on_rounded
                      : Icons.flash_off_rounded,
                  label: session.flashMode == ScannerFlashMode.torch
                      ? context.patramText(
                          english: 'Turn flash off',
                          hindi: 'फ़्लैश बंद करें',
                        )
                      : context.patramText(
                          english: 'Turn flash on',
                          hindi: 'फ़्लैश चालू करें',
                        ),
                  selected: session.flashMode == ScannerFlashMode.torch,
                  onPressed: controlsEnabled && session.flashAvailable
                      ? scannerController.toggleFlash
                      : null,
                ),
              ),
              Align(
                alignment: AlignmentDirectional.topEnd,
                child: _ZoomValue(zoom: session.zoom),
              ),
            ],
          ),
        ),
        PositionedDirectional(
          start: AppSpacing.lg,
          end: AppSpacing.lg,
          bottom: AppSpacing.xl,
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (view.failure case final failure?) ...[
                  ScannerNotice(
                    message: _noticeFor(context, failure),
                    onDismiss: scannerController.clearFailure,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _PageCount(
                      count: view.batch.pages.length,
                      maximumPages: view.batch.maximumPages,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    const _LiveScannerGuidance(),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    ScannerControlButton(
                      icon: Icons.photo_library_outlined,
                      label: context.patramText(
                        english: 'Import from gallery',
                        hindi: 'गैलरी से चुनें',
                      ),
                      onPressed: controlsEnabled
                          ? scannerController.importFromGallery
                          : null,
                    ),
                    ScannerCaptureButton(
                      isBusy: view.status == ScannerStatus.capturing,
                      onPressed: controlsEnabled
                          ? scannerController.capture
                          : null,
                    ),
                    session.cameras.length > 1
                        ? ScannerControlButton(
                            icon: Icons.cameraswitch_outlined,
                            label: context.patramText(
                              english: 'Switch camera',
                              hindi: 'कैमरा बदलें',
                            ),
                            onPressed: controlsEnabled
                                ? scannerController.switchCamera
                                : null,
                          )
                        : const SizedBox.square(dimension: AppSpacing.target),
                  ],
                ),
                if (view.batch.pages.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.md),
                  PrimaryButton(
                    label: _continueLabel(context, view.batch.pages.length),
                    icon: Icons.arrow_forward_rounded,
                    expand: false,
                    onPressed: controlsEnabled
                        ? scannerController.finishSession
                        : null,
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _LiveDetectionGuide extends ConsumerWidget {
  const _LiveDetectionGuide({required this.controller});

  final CameraController controller;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final corners = ref.watch(
      scannerControllerProvider.select((state) => state.liveDetection?.corners),
    );
    if (corners == null) {
      return const SizedBox.shrink();
    }
    final previewSize = controller.value.previewSize;
    final sourceAspectRatio = previewSize == null || previewSize.width == 0
        ? 3 / 4
        : previewSize.height / previewSize.width;
    return IgnorePointer(
      child: RepaintBoundary(
        child: AnimatedDocumentGuide(
          corners: corners,
          sourceAspectRatio: sourceAspectRatio,
        ),
      ),
    );
  }
}

class _LiveDetectionConfidence extends ConsumerWidget {
  const _LiveDetectionConfidence();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detection = ref.watch(
      scannerControllerProvider.select((state) => state.liveDetection),
    );
    return DetectionConfidenceIndicator(detection: detection);
  }
}

class _LiveScannerGuidance extends ConsumerWidget {
  const _LiveScannerGuidance();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strength = ref.watch(
      scannerControllerProvider.select(
        (state) => state.liveDetection?.strength,
      ),
    );
    return _ScannerGuidance(strength: strength);
  }
}

class _LiveAutoCaptureCountdown extends ConsumerWidget {
  const _LiveAutoCaptureCountdown();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final remaining = ref.watch(
      scannerControllerProvider.select((state) => state.autoCaptureCountdown),
    );
    return _AutoCaptureCountdown(remainingSeconds: remaining);
  }
}

class _AutoCaptureCountdown extends StatelessWidget {
  const _AutoCaptureCountdown({required this.remainingSeconds});

  final int? remainingSeconds;

  @override
  Widget build(BuildContext context) {
    final remaining = remainingSeconds;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return AnimatedSwitcher(
      duration: reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 180),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, animation) {
        return FadeTransition(
          opacity: animation,
          child: ScaleTransition(scale: animation, child: child),
        );
      },
      child: remaining == null
          ? const SizedBox.shrink()
          : Semantics(
              key: ValueKey(remaining),
              container: true,
              liveRegion: true,
              label: context.patramText(
                english: 'Automatic capture in $remaining',
                hindi: '$remaining सेकंड में अपने आप कैप्चर होगा',
              ),
              child: ExcludeSemantics(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.scrim,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Theme.of(context).colorScheme.secondary,
                      width: AppSpacing.xxs,
                    ),
                  ),
                  child: SizedBox.square(
                    dimension: AppSpacing.hero + AppSpacing.xxl,
                    child: Center(
                      child: Text(
                        '$remaining',
                        style: Theme.of(context).textTheme.displaySmall
                            ?.copyWith(
                              color: Theme.of(context).colorScheme.onPrimary,
                            ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}

class _CropReviewView extends ConsumerWidget {
  const _CropReviewView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(scannerControllerProvider);
    final controller = ref.read(scannerControllerProvider.notifier);
    final draft = state.cropDraft;
    if (draft == null) {
      return LoadingView(
        message: context.patramText(
          english: 'Preparing crop',
          hindi: 'क्रॉप तैयार हो रहा है',
        ),
      );
    }
    final theme = Theme.of(context);
    final detected = draft.analysis.detection.isDetected;
    final isConfirming = state.status == ScannerStatus.confirmingCrop;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.sm,
            AppSpacing.lg,
            AppSpacing.sm,
          ),
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    detected
                        ? context.patramText(
                            english:
                                'Edges found automatically. Adjust any corner that is not exact.',
                            hindi:
                                'किनारे अपने आप मिल गए हैं। जो कोना सही न हो, उसे समायोजित करें।',
                          )
                        : context.patramText(
                            english:
                                'Edges need review. Move each corner to the page boundary.',
                            hindi:
                                'किनारों की जाँच करें। हर कोने को पृष्ठ की सीमा पर रखें।',
                          ),
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              _PageCount(
                count: state.batch.pages.length + 1,
                maximumPages: state.batch.maximumPages,
              ),
            ],
          ),
        ),
        Expanded(
          child: DocumentCropEditor(
            draft: draft,
            onCornerChanged: controller.updateCropCorner,
          ),
        ),
        Material(
          color: theme.colorScheme.surface,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!draft.canConfirm)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: Text(
                        context.patramText(
                          english:
                              'Move the corners so they outline one complete page.',
                          hindi: 'कोनों को इस तरह रखें कि पूरा पृष्ठ घिर जाए।',
                        ),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.error,
                        ),
                      ),
                    ),
                  if (state.failure case final failure?) ...[
                    ScannerNotice(
                      message: _noticeFor(context, failure),
                      onDismiss: controller.clearFailure,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: [
                      SecondaryButton(
                        label: context.patramText(
                          english: 'Retake',
                          hindi: 'फिर से लें',
                        ),
                        icon: Icons.replay_rounded,
                        expand: false,
                        onPressed: isConfirming ? null : controller.retakeCrop,
                      ),
                      SecondaryButton(
                        label: context.patramText(
                          english: 'Rotate',
                          hindi: 'घुमाएँ',
                        ),
                        icon: Icons.rotate_90_degrees_cw_outlined,
                        expand: false,
                        onPressed: isConfirming
                            ? null
                            : controller.rotateCropClockwise,
                      ),
                      PrimaryButton(
                        label: context.patramText(
                          english: 'Continue',
                          hindi: 'जारी रखें',
                        ),
                        icon: Icons.arrow_forward_rounded,
                        expand: false,
                        isLoading: isConfirming,
                        loadingSemanticLabel: context.patramText(
                          english: 'Flattening page',
                          hindi: 'पृष्ठ सीधा किया जा रहा है',
                        ),
                        onPressed: draft.canConfirm && !isConfirming
                            ? controller.confirmCrop
                            : null,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _PageLimitView extends StatelessWidget {
  const _PageLimitView({
    required this.pageCount,
    required this.maximumPages,
    required this.onContinue,
  });

  final int pageCount;
  final int maximumPages;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Center(
        child: EmptyState(
          icon: Icons.library_books_outlined,
          title: context.patramText(
            english: '$pageCount pages ready',
            hindi: '$pageCount पृष्ठ तैयार हैं',
          ),
          message: context.patramText(
            english: maximumPages == 25
                ? 'This version supports up to 25 pages per document. Continue with the pages in capture order.'
                : 'This scan has reached the $maximumPages-page limit. Continue with the pages in capture order.',
            hindi: maximumPages == 25
                ? 'यह संस्करण प्रति दस्तावेज़ अधिकतम 25 पृष्ठों का समर्थन करता है। पृष्ठों को उसी क्रम में आगे बढ़ाएँ।'
                : 'यह स्कैन $maximumPages पृष्ठों की सीमा तक पहुँच गया है। पृष्ठों को उसी क्रम में आगे बढ़ाएँ।',
          ),
          action: PrimaryButton(
            label: context.patramText(english: 'Continue', hindi: 'जारी रखें'),
            icon: Icons.arrow_forward_rounded,
            onPressed: onContinue,
          ),
        ),
      ),
    );
  }
}

class _ScannerPageLimitBody extends ConsumerWidget {
  const _ScannerPageLimitBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final batch = ref.watch(
      scannerControllerProvider.select((state) => state.batch),
    );
    return _PageLimitView(
      pageCount: batch.pages.length,
      maximumPages: batch.maximumPages,
      onContinue: ref.read(scannerControllerProvider.notifier).finishSession,
    );
  }
}

class _PageCount extends StatelessWidget {
  const _PageCount({required this.count, required this.maximumPages});

  final int count;
  final int maximumPages;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final label = count == 0
        ? context.patramText(english: 'First page', hindi: 'पहला पृष्ठ')
        : context.patramText(
            english: maximumPages == ScanBatch.unlimitedMaximumPages
                ? 'Page $count'
                : 'Page $count of $maximumPages',
            hindi: maximumPages == ScanBatch.unlimitedMaximumPages
                ? 'पृष्ठ $count'
                : 'पृष्ठ $count, कुल $maximumPages',
          );
    return Semantics(
      label: label,
      child: ExcludeSemantics(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.scrim,
            borderRadius: BorderRadius.circular(AppRadius.full),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.xs,
            ),
            child: Text(
              label,
              style: theme.textTheme.labelLarge?.copyWith(
                color: colors.onPrimary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ZoomValue extends StatelessWidget {
  const _ZoomValue({required this.zoom});

  final double zoom;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final label = '${zoom.toStringAsFixed(1)}×';

    return Semantics(
      label: context.patramText(
        english: 'Camera zoom $label',
        hindi: 'कैमरा ज़ूम $label',
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.scrim,
          borderRadius: BorderRadius.circular(AppRadius.full),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.xs,
          ),
          child: Text(
            label,
            style: theme.textTheme.labelLarge?.copyWith(
              color: colors.onPrimary,
            ),
          ),
        ),
      ),
    );
  }
}

class _ScannerGuidance extends StatelessWidget {
  const _ScannerGuidance({required this.strength});

  final DetectionStrength? strength;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final message = strength == DetectionStrength.strong
        ? context.patramText(
            english: 'Hold steady and capture',
            hindi: 'स्थिर रखें और कैप्चर करें',
          )
        : context.patramText(
            english: 'Keep the full page inside the guides',
            hindi: 'पूरा पृष्ठ गाइड के भीतर रखें',
          );

    return Flexible(
      child: Semantics(
        label: message,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.scrim,
            borderRadius: BorderRadius.circular(AppRadius.full),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.xs,
            ),
            child: Text(
              message,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onPrimary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ScannerBlockingError extends StatelessWidget {
  const _ScannerBlockingError({required this.failure, required this.onRetry});

  final ScannerFailure? failure;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final copy = _blockingCopyFor(context, failure?.kind);
    return ErrorView(
      title: copy.title,
      message: copy.message,
      retryLabel: context.patramText(
        english: 'Try again',
        hindi: 'फिर प्रयास करें',
      ),
      onRetry: onRetry,
    );
  }
}

class _ScannerBlockingErrorBody extends ConsumerWidget {
  const _ScannerBlockingErrorBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final failure = ref.watch(
      scannerControllerProvider.select((state) => state.failure),
    );
    return _ScannerBlockingError(
      failure: failure,
      onRetry: ref.read(scannerControllerProvider.notifier).retry,
    );
  }
}

({String title, String message}) _blockingCopyFor(
  BuildContext context,
  ScannerFailureKind? kind,
) {
  return switch (kind) {
    ScannerFailureKind.permissionDenied => (
      title: context.patramText(
        english: 'Camera access is off',
        hindi: 'कैमरा अनुमति बंद है',
      ),
      message: context.patramText(
        english:
            'Allow camera access in Android Settings, then return to scan your document.',
        hindi:
            'Android सेटिंग्स में कैमरा अनुमति दें, फिर दस्तावेज़ स्कैन करने के लिए लौटें।',
      ),
    ),
    ScannerFailureKind.permissionRestricted => (
      title: context.patramText(
        english: 'Camera access is restricted',
        hindi: 'कैमरा उपयोग प्रतिबंधित है',
      ),
      message: context.patramText(
        english:
            'This device does not currently allow Patram to use the camera.',
        hindi: 'यह डिवाइस अभी Patram को कैमरा उपयोग नहीं करने देता।',
      ),
    ),
    ScannerFailureKind.noCamera => (
      title: context.patramText(
        english: 'No camera is available',
        hindi: 'कैमरा उपलब्ध नहीं है',
      ),
      message: context.patramText(
        english: 'Patram could not find a camera that can capture this page.',
        hindi: 'Patram को इस पृष्ठ को कैप्चर करने वाला कैमरा नहीं मिला।',
      ),
    ),
    ScannerFailureKind.detectionFailed || ScannerFailureKind.cropFailed => (
      title: context.patramText(
        english: 'This page could not be prepared',
        hindi: 'यह पृष्ठ तैयार नहीं हो सका',
      ),
      message: context.patramText(
        english:
            'The original image is unchanged. Try capturing the page again.',
        hindi: 'मूल छवि सुरक्षित है। पृष्ठ को फिर से कैप्चर करें।',
      ),
    ),
    _ => (
      title: context.patramText(
        english: 'Camera could not start',
        hindi: 'कैमरा शुरू नहीं हो सका',
      ),
      message: context.patramText(
        english:
            'Your confirmed pages are safe. Try starting the camera again.',
        hindi: 'आपके पुष्टि किए गए पृष्ठ सुरक्षित हैं। कैमरा फिर शुरू करें।',
      ),
    ),
  };
}

String _noticeFor(BuildContext context, ScannerFailure failure) {
  return switch (failure.kind) {
    ScannerFailureKind.captureFailed => context.patramText(
      english: 'The page was not captured. Hold steady and try again.',
      hindi: 'पृष्ठ कैप्चर नहीं हुआ। स्थिर रखें और फिर प्रयास करें।',
    ),
    ScannerFailureKind.importFailed => context.patramText(
      english: 'The image was not imported. Choose it again when ready.',
      hindi: 'छवि आयात नहीं हुई। तैयार होने पर उसे फिर चुनें।',
    ),
    ScannerFailureKind.controlUnavailable => context.patramText(
      english: 'That camera control is not available on this device.',
      hindi: 'यह कैमरा नियंत्रण इस डिवाइस पर उपलब्ध नहीं है।',
    ),
    ScannerFailureKind.detectionFailed => context.patramText(
      english:
          'Automatic edges are unavailable. Retake this page to try again.',
      hindi: 'किनारे अपने आप नहीं मिले। पृष्ठ को फिर से कैप्चर करें।',
    ),
    ScannerFailureKind.cropFailed => context.patramText(
      english:
          'The page could not be flattened. Adjust the corners and try again.',
      hindi: 'पृष्ठ सीधा नहीं हो सका। कोनों को समायोजित करके फिर प्रयास करें।',
    ),
    ScannerFailureKind.storageFailed => context.patramText(
      english: 'Patram could not safely update this scan. Try again.',
      hindi: 'Patram इस स्कैन को सुरक्षित रूप से अपडेट नहीं कर सका।',
    ),
    ScannerFailureKind.documentLimitReached => context.patramText(
      english:
          'Free version supports up to 25 pages per document. Upgrade to Patram Premium to scan documents with more than 25 pages.',
      hindi:
          'मुफ़्त संस्करण प्रति दस्तावेज़ अधिकतम 25 पृष्ठों का समर्थन करता है। 25 से अधिक पृष्ठ स्कैन करने के लिए पत्रम् प्रीमियम में अपग्रेड करें।',
    ),
    _ => context.patramText(
      english: 'The scanner could not complete that action. Try again.',
      hindi: 'स्कैनर यह कार्य पूरा नहीं कर सका। फिर प्रयास करें।',
    ),
  };
}

String _continueLabel(BuildContext context, int pageCount) {
  return pageCount == 1
      ? context.patramText(
          english: 'Continue with 1 page',
          hindi: '1 पृष्ठ के साथ जारी रखें',
        )
      : context.patramText(
          english: 'Continue with $pageCount pages',
          hindi: '$pageCount पृष्ठों के साथ जारी रखें',
        );
}
