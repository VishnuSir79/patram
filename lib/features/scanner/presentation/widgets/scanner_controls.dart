import 'package:flutter/material.dart';
import 'package:patram/app/theme/radius.dart';
import 'package:patram/app/theme/spacing.dart';
import 'package:patram/core/localization/patram_localizations.dart';

/// Compact camera control with camera-optimized contrast and semantics.
class ScannerControlButton extends StatelessWidget {
  /// Creates a camera overlay control.
  const ScannerControlButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.selected = false,
    super.key,
  });

  /// Control icon.
  final IconData icon;

  /// Visible tooltip and screen-reader label.
  final String label;

  /// Action callback, or null when unavailable.
  final VoidCallback? onPressed;

  /// Whether the control represents an active mode.
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Semantics(
      button: true,
      enabled: onPressed != null,
      label: label,
      onTap: onPressed,
      selected: selected,
      child: ExcludeSemantics(
        child: IconButton(
          tooltip: label,
          onPressed: onPressed,
          icon: Icon(icon),
          style: ButtonStyle(
            backgroundColor: WidgetStatePropertyAll(
              selected ? colors.primary : colors.scrim,
            ),
            foregroundColor: WidgetStatePropertyAll(colors.onPrimary),
            minimumSize: const WidgetStatePropertyAll(
              Size.square(AppSpacing.target),
            ),
            shape: const WidgetStatePropertyAll(CircleBorder()),
          ),
        ),
      ),
    );
  }
}

/// Familiar, high-contrast still-image shutter control.
class ScannerCaptureButton extends StatelessWidget {
  /// Creates the scanner shutter.
  const ScannerCaptureButton({
    required this.onPressed,
    this.isBusy = false,
    super.key,
  });

  /// Explicit user capture action, or null when unavailable.
  final VoidCallback? onPressed;

  /// Whether capture is currently in progress.
  final bool isBusy;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final effectiveOnPressed = isBusy ? null : onPressed;
    final captureLabel = context.patramText(
      english: 'Capture page',
      hindi: 'पृष्ठ कैप्चर करें',
    );

    return Semantics(
      button: true,
      enabled: effectiveOnPressed != null,
      label: captureLabel,
      liveRegion: isBusy,
      onTap: effectiveOnPressed,
      value: isBusy
          ? context.patramText(english: 'Capturing', hindi: 'कैप्चर हो रहा है')
          : null,
      child: ExcludeSemantics(
        child: SizedBox.square(
          dimension: AppSpacing.hero + AppSpacing.xs,
          child: IconButton(
            tooltip: captureLabel,
            onPressed: effectiveOnPressed,
            padding: const EdgeInsets.all(AppSpacing.xxs),
            icon: Container(
              width: AppSpacing.hero,
              height: AppSpacing.hero,
              decoration: BoxDecoration(
                color: colors.primary,
                shape: BoxShape.circle,
                border: Border.all(
                  color: colors.onPrimary,
                  width: AppSpacing.xxs,
                ),
              ),
              child: isBusy
                  ? Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: CircularProgressIndicator(
                        color: colors.onPrimary,
                        strokeWidth: AppSpacing.optical,
                      ),
                    )
                  : Icon(Icons.camera_alt_outlined, color: colors.onPrimary),
            ),
          ),
        ),
      ),
    );
  }
}

/// Non-blocking, dismissible scanner operation notice.
class ScannerNotice extends StatelessWidget {
  /// Creates a visible and announced scanner notice.
  const ScannerNotice({
    required this.message,
    required this.onDismiss,
    super.key,
  });

  /// Consequence-first user message.
  final String message;

  /// Dismiss action.
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Semantics(
      container: true,
      label: message,
      liveRegion: true,
      child: Material(
        color: colors.errorContainer,
        borderRadius: BorderRadius.circular(AppRadius.control),
        child: Padding(
          padding: const EdgeInsetsDirectional.only(
            start: AppSpacing.md,
            top: AppSpacing.xs,
            bottom: AppSpacing.xs,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  message,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.onErrorContainer,
                  ),
                ),
              ),
              IconButton(
                tooltip: context.patramText(english: 'Dismiss', hindi: 'हटाएँ'),
                onPressed: onDismiss,
                color: colors.onErrorContainer,
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
