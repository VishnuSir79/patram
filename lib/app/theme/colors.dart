import 'package:flutter/material.dart';

abstract final class AppColors {
  static const lightCanvas = Color(0xFFF8F6F1);
  static const lightSurface = Color(0xFFFFFFFF);
  static const lightSurfaceSubtle = Color(0xFFF1EEE7);
  static const lightSurfaceStrong = Color(0xFFE6E0D8);
  static const lightInk = Color(0xFF211E20);
  static const lightInkMuted = Color(0xFF615B60);
  static const lightPrimary = Color(0xFF583B52);
  static const lightPrimaryPressed = Color(0xFF432C3E);
  static const lightPrimaryContainer = Color(0xFFEADCE5);
  static const lightOnPrimaryContainer = Color(0xFF3C2437);
  static const lightAccent = Color(0xFF9A5A38);
  static const lightOutline = Color(0xFF7D747A);
  static const lightOutlineSubtle = Color(0xFFC9C2BD);
  static const lightFocus = Color(0xFF7A4C70);
  static const lightSuccess = Color(0xFF2D6A55);
  static const lightWarning = Color(0xFF7A5A13);
  static const lightError = Color(0xFFA33B3E);

  static const darkCanvas = Color(0xFF171416);
  static const darkSurface = Color(0xFF201C1F);
  static const darkSurfaceSubtle = Color(0xFF292327);
  static const darkSurfaceStrong = Color(0xFF352D32);
  static const darkInk = Color(0xFFF4EEF2);
  static const darkInkMuted = Color(0xFFC9BEC5);
  static const darkPrimary = Color(0xFFD7B8CC);
  static const darkOnPrimary = Color(0xFF35222F);
  static const darkPrimaryContainer = Color(0xFF503747);
  static const darkOnPrimaryContainer = Color(0xFFF3DFEC);
  static const darkAccent = Color(0xFFE0A27C);
  static const darkOnAccent = Color(0xFF321508);
  static const darkOutline = Color(0xFF988B93);
  static const darkOutlineSubtle = Color(0xFF554B50);
  static const darkFocus = Color(0xFFE1B5D3);
  static const darkError = Color(0xFFFFB3B5);
  static const darkOnError = Color(0xFF4C0007);

  static const lightScheme = ColorScheme(
    brightness: Brightness.light,
    primary: lightPrimary,
    onPrimary: Colors.white,
    primaryContainer: lightPrimaryContainer,
    onPrimaryContainer: lightOnPrimaryContainer,
    secondary: lightAccent,
    onSecondary: Colors.white,
    secondaryContainer: Color(0xFFF3E1D6),
    onSecondaryContainer: Color(0xFF572D19),
    tertiary: lightSuccess,
    onTertiary: Colors.white,
    tertiaryContainer: Color(0xFFDDEDE6),
    onTertiaryContainer: Color(0xFF174A39),
    error: lightError,
    onError: Colors.white,
    errorContainer: Color(0xFFF5DDDE),
    onErrorContainer: Color(0xFF6D2028),
    surface: lightSurface,
    onSurface: lightInk,
    surfaceContainerLowest: lightSurface,
    surfaceContainerLow: lightCanvas,
    surfaceContainer: lightSurfaceSubtle,
    surfaceContainerHigh: lightSurfaceStrong,
    surfaceContainerHighest: Color(0xFFDDD6CF),
    onSurfaceVariant: lightInkMuted,
    outline: lightOutline,
    outlineVariant: lightOutlineSubtle,
    shadow: Color(0x24000000),
    scrim: Color(0x99000000),
    inverseSurface: lightInk,
    onInverseSurface: lightCanvas,
    inversePrimary: Color(0xFFD7B8CC),
    surfaceTint: Colors.transparent,
  );

  static const darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: darkPrimary,
    onPrimary: darkOnPrimary,
    primaryContainer: darkPrimaryContainer,
    onPrimaryContainer: darkOnPrimaryContainer,
    secondary: darkAccent,
    onSecondary: darkOnAccent,
    secondaryContainer: Color(0xFF5B3523),
    onSecondaryContainer: Color(0xFFFFDBCA),
    tertiary: Color(0xFF88D0B2),
    onTertiary: Color(0xFF003828),
    tertiaryContainer: Color(0xFF174A39),
    onTertiaryContainer: Color(0xFFDDEDE6),
    error: darkError,
    onError: darkOnError,
    errorContainer: Color(0xFF6D2028),
    onErrorContainer: Color(0xFFFFDADB),
    surface: darkSurface,
    onSurface: darkInk,
    surfaceContainerLowest: darkCanvas,
    surfaceContainerLow: darkSurface,
    surfaceContainer: darkSurfaceSubtle,
    surfaceContainerHigh: darkSurfaceStrong,
    surfaceContainerHighest: Color(0xFF443A40),
    onSurfaceVariant: darkInkMuted,
    outline: darkOutline,
    outlineVariant: darkOutlineSubtle,
    shadow: Colors.black,
    scrim: Color(0xB3000000),
    inverseSurface: darkInk,
    onInverseSurface: darkCanvas,
    inversePrimary: lightPrimary,
    surfaceTint: Colors.transparent,
  );

  static Color canvas(Brightness brightness) {
    return brightness == Brightness.light ? lightCanvas : darkCanvas;
  }

  static Color focus(Brightness brightness) {
    return brightness == Brightness.light ? lightFocus : darkFocus;
  }
}
