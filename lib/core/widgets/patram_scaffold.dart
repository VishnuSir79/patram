import 'package:flutter/material.dart';
import 'package:patram/app/theme/spacing.dart';

/// The standard responsive page frame for Patram content screens.
///
/// It applies safe-area handling, a bounded reading width, and theme-token
/// spacing while preserving Material [Scaffold] behavior.
class PatramScaffold extends StatelessWidget {
  /// Creates a standard Patram page frame.
  const PatramScaffold({
    required this.body,
    this.appBar,
    this.floatingActionButton,
    this.floatingActionButtonLocation,
    this.bottomNavigationBar,
    this.contentPadding,
    this.constrainBody = true,
    this.maxBodyWidth = AppSpacing.maxContentWidth,
    this.resizeToAvoidBottomInset = true,
    super.key,
  });

  /// Primary page content.
  final Widget body;

  /// Optional Material app bar.
  final PreferredSizeWidget? appBar;

  /// Optional primary floating action.
  final Widget? floatingActionButton;

  /// Placement of [floatingActionButton].
  final FloatingActionButtonLocation? floatingActionButtonLocation;

  /// Optional bottom navigation or persistent bottom action area.
  final Widget? bottomNavigationBar;

  /// Padding around the bounded body content.
  ///
  /// When omitted, the standard phone screen margin is applied.
  final EdgeInsetsGeometry? contentPadding;

  /// Whether to cap the body's readable width on larger displays.
  final bool constrainBody;

  /// Maximum readable width when [constrainBody] is enabled.
  final double maxBodyWidth;

  /// Whether the body resizes to avoid the on-screen keyboard.
  final bool resizeToAvoidBottomInset;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final horizontalPadding = width < AppSpacing.compactBreakpoint
        ? AppSpacing.md
        : width >= AppSpacing.expandedBreakpoint
        ? AppSpacing.xxl
        : AppSpacing.lg;
    final padding =
        contentPadding ?? EdgeInsets.symmetric(horizontal: horizontalPadding);
    final paddedBody = Padding(padding: padding, child: body);
    final responsiveBody = constrainBody
        ? Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxBodyWidth),
              child: paddedBody,
            ),
          )
        : paddedBody;

    return Scaffold(
      appBar: appBar,
      body: SafeArea(top: appBar == null, child: responsiveBody),
      floatingActionButton: floatingActionButton,
      floatingActionButtonLocation: floatingActionButtonLocation,
      bottomNavigationBar: bottomNavigationBar,
      resizeToAvoidBottomInset: resizeToAvoidBottomInset,
    );
  }
}
