import 'package:flutter/material.dart';
import 'package:patram/app/theme/spacing.dart';

/// A full-view loading state with a clear assistive-technology announcement.
class LoadingView extends StatelessWidget {
  /// Creates a centered loading state.
  const LoadingView({required this.message, super.key});

  /// Progress description shown and announced to the user.
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Semantics(
          container: true,
          label: message,
          liveRegion: true,
          child: ExcludeSemantics(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(),
                const SizedBox(height: AppSpacing.xl),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
