import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:patram/app/theme/radius.dart';
import 'package:patram/app/theme/spacing.dart';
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
    final state = ref.watch(scannerControllerProvider);
    ref.listen<ScannerState>(scannerControllerProvider, (previous, next) {
      if (previous?.status != ScannerStatus.completed &&
          next.status == ScannerStatus.completed) {
        unawaited(widget.onSessionReady(next.batch.pages));
      }
    });

    final title =
        state.status == ScannerStatus.reviewingCrop ||
            state.status == ScannerStatus.confirmingCrop
        ? 'Adjust Page'
        : 'Scan Document';

    return PatramScaffold(
      appBar: PatramAppBar(title: title),
      constrainBody: false,
      contentPadding: const EdgeInsets.all(AppSpacing.none),
      body: switch (state.status) {
        ScannerStatus.initializing => const LoadingView(
          message: 'Starting camera',
        ),
        ScannerStatus.suspended => const LoadingView(
          message: 'Restoring camera',
        ),
        ScannerStatus.importing => const LoadingView(
          message: 'Opening photo picker',
        ),
        ScannerStatus.processing => const LoadingView(
          message: 'Finding page edges',
        ),
        ScannerStatus.completed => const LoadingView(
          message: 'Preparing pages',
        ),
        ScannerStatus.error => _ScannerBlockingError(
          failure: state.failure,
          onRetry: ref.read(scannerControllerProvider.notifier).retry,
        ),
        ScannerStatus.reviewingCrop ||
        ScannerStatus.confirmingCrop => _CropReviewView(state: state),
        ScannerStatus.pageLimitReached => _PageLimitView(
          pageCount: state.batch.pages.length,
          maximumPages: state.batch.maximumPages,
          onContinue: ref
              .read(scannerControllerProvider.notifier)
              .finishSession,
        ),
        ScannerStatus.ready ||
        ScannerStatus.capturing => _ScannerCameraView(state: state),
      },
    );
  }
}

class _ScannerCameraView extends ConsumerWidget {
  const _ScannerCameraView({required this.state});

  final ScannerState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cameraController = ref.watch(scannerPreviewControllerProvider);
    final scannerController = ref.read(scannerControllerProvider.notifier);
    final session = state.session;
    if (cameraController == null ||
        !cameraController.value.isInitialized ||
        session == null) {
      return const LoadingView(message: 'Starting camera');
    }

    final controlsEnabled = state.controlsEnabled;
    return Stack(
      fit: StackFit.expand,
      children: [
        ScannerPreviewSurface(
          controller: cameraController,
          detection: state.liveDetection,
          focusPoint: state.focusPoint,
          onFocus: controlsEnabled ? scannerController.focusAt : null,
          onZoomStart: controlsEnabled
              ? scannerController.beginZoomGesture
              : null,
          onZoomUpdate: controlsEnabled
              ? scannerController.updateZoomGesture
              : null,
          onZoomEnd: controlsEnabled ? scannerController.endZoomGesture : null,
        ),
        PositionedDirectional(
          top: AppSpacing.md,
          start: AppSpacing.md,
          end: AppSpacing.md,
          child: Stack(
            alignment: Alignment.topCenter,
            children: [
              DetectionConfidenceIndicator(detection: state.liveDetection),
              Align(
                alignment: AlignmentDirectional.topStart,
                child: ScannerControlButton(
                  icon: session.flashMode == ScannerFlashMode.torch
                      ? Icons.flash_on_rounded
                      : Icons.flash_off_rounded,
                  label: session.flashMode == ScannerFlashMode.torch
                      ? 'Turn flash off'
                      : 'Turn flash on',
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
                if (state.failure case final failure?) ...[
                  ScannerNotice(
                    message: _noticeFor(failure),
                    onDismiss: scannerController.clearFailure,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _PageCount(
                      count: state.batch.pages.length,
                      maximumPages: state.batch.maximumPages,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    _ScannerGuidance(detection: state.liveDetection),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    ScannerControlButton(
                      icon: Icons.photo_library_outlined,
                      label: 'Import from gallery',
                      onPressed: controlsEnabled
                          ? scannerController.importFromGallery
                          : null,
                    ),
                    ScannerCaptureButton(
                      isBusy: state.status == ScannerStatus.capturing,
                      onPressed: controlsEnabled
                          ? scannerController.capture
                          : null,
                    ),
                    session.cameras.length > 1
                        ? ScannerControlButton(
                            icon: Icons.cameraswitch_outlined,
                            label: 'Switch camera',
                            onPressed: controlsEnabled
                                ? scannerController.switchCamera
                                : null,
                          )
                        : const SizedBox.square(dimension: AppSpacing.target),
                  ],
                ),
                if (state.canFinish) ...[
                  const SizedBox(height: AppSpacing.md),
                  PrimaryButton(
                    label: _continueLabel(state.batch.pages.length),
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

class _CropReviewView extends ConsumerWidget {
  const _CropReviewView({required this.state});

  final ScannerState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(scannerControllerProvider.notifier);
    final draft = state.cropDraft;
    if (draft == null) {
      return const LoadingView(message: 'Preparing crop');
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
                        ? 'Edges found automatically. Adjust any corner that is not exact.'
                        : 'Edges need review. Move each corner to the page boundary.',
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
                        'Move the corners so they outline one complete page.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.error,
                        ),
                      ),
                    ),
                  if (state.failure case final failure?) ...[
                    ScannerNotice(
                      message: _noticeFor(failure),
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
                        label: 'Retake',
                        icon: Icons.replay_rounded,
                        expand: false,
                        onPressed: isConfirming ? null : controller.retakeCrop,
                      ),
                      SecondaryButton(
                        label: 'Rotate',
                        icon: Icons.rotate_90_degrees_cw_outlined,
                        expand: false,
                        onPressed: isConfirming
                            ? null
                            : controller.rotateCropClockwise,
                      ),
                      PrimaryButton(
                        label: 'Continue',
                        icon: Icons.arrow_forward_rounded,
                        expand: false,
                        isLoading: isConfirming,
                        loadingSemanticLabel: 'Flattening page',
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
          title: '$pageCount pages ready',
          message:
              'This scan has reached the $maximumPages-page limit. Continue with the pages in capture order.',
          action: PrimaryButton(
            label: 'Continue',
            icon: Icons.arrow_forward_rounded,
            onPressed: onContinue,
          ),
        ),
      ),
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
    final label = count == 0 ? 'First page' : 'Page $count of $maximumPages';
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
      label: 'Camera zoom $label',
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
  const _ScannerGuidance({required this.detection});

  final DocumentDetection? detection;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final message = detection?.strength == DetectionStrength.strong
        ? 'Hold steady and capture'
        : 'Keep the full page inside the guides';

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
    final copy = _blockingCopyFor(failure?.kind);
    return ErrorView(
      title: copy.title,
      message: copy.message,
      retryLabel: 'Try again',
      onRetry: onRetry,
    );
  }
}

({String title, String message}) _blockingCopyFor(ScannerFailureKind? kind) {
  return switch (kind) {
    ScannerFailureKind.permissionDenied => (
      title: 'Camera access is off',
      message:
          'Allow camera access in Android Settings, then return to scan your document.',
    ),
    ScannerFailureKind.permissionRestricted => (
      title: 'Camera access is restricted',
      message: 'This device does not currently allow Patram to use the camera.',
    ),
    ScannerFailureKind.noCamera => (
      title: 'No camera is available',
      message: 'Patram could not find a camera that can capture this page.',
    ),
    ScannerFailureKind.detectionFailed || ScannerFailureKind.cropFailed => (
      title: 'This page could not be prepared',
      message: 'The original image is unchanged. Try capturing the page again.',
    ),
    _ => (
      title: 'Camera could not start',
      message: 'Your confirmed pages are safe. Try starting the camera again.',
    ),
  };
}

String _noticeFor(ScannerFailure failure) {
  return switch (failure.kind) {
    ScannerFailureKind.captureFailed =>
      'The page was not captured. Hold steady and try again.',
    ScannerFailureKind.importFailed =>
      'The image was not imported. Choose it again when ready.',
    ScannerFailureKind.controlUnavailable =>
      'That camera control is not available on this device.',
    ScannerFailureKind.detectionFailed =>
      'Automatic edges are unavailable. Retake this page to try again.',
    ScannerFailureKind.cropFailed =>
      'The page could not be flattened. Adjust the corners and try again.',
    ScannerFailureKind.storageFailed =>
      'Patram could not safely update this scan. Try again.',
    ScannerFailureKind.documentLimitReached =>
      'This scan already contains the maximum 25 pages.',
    _ => 'The scanner could not complete that action. Try again.',
  };
}

String _continueLabel(int pageCount) {
  return pageCount == 1
      ? 'Continue with 1 page'
      : 'Continue with $pageCount pages';
}
