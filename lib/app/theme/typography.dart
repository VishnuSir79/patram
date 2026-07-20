import 'package:flutter/material.dart';

abstract final class AppTypography {
  static const latinFamily = 'IBM Plex Sans';
  static const devanagariFamily = 'IBM Plex Sans Devanagari';
  static const fallbackFamilies = <String>[devanagariFamily];

  static TextTheme textTheme({required Color ink, required Color mutedInk}) {
    return TextTheme(
      displayLarge: _style(32, 42, FontWeight.w600, ink),
      displayMedium: _style(28, 38, FontWeight.w600, ink),
      displaySmall: _style(24, 34, FontWeight.w600, ink),
      headlineLarge: _style(28, 38, FontWeight.w600, ink),
      headlineMedium: _style(24, 34, FontWeight.w600, ink),
      headlineSmall: _style(20, 30, FontWeight.w600, ink),
      titleLarge: _style(20, 30, FontWeight.w600, ink),
      titleMedium: _style(18, 27, FontWeight.w500, ink),
      titleSmall: _style(16, 24, FontWeight.w500, ink),
      bodyLarge: _style(16, 25, FontWeight.w400, ink),
      bodyMedium: _style(14, 22, FontWeight.w400, mutedInk),
      bodySmall: _style(12, 18, FontWeight.w400, mutedInk),
      labelLarge: _style(14, 20, FontWeight.w500, ink),
      labelMedium: _style(12, 18, FontWeight.w500, mutedInk),
      labelSmall: _style(12, 18, FontWeight.w400, mutedInk),
    );
  }

  static TextStyle _style(
    double size,
    double height,
    FontWeight weight,
    Color color,
  ) {
    return TextStyle(
      color: color,
      fontFamily: latinFamily,
      fontFamilyFallback: fallbackFamilies,
      fontSize: size,
      height: height / size,
      fontWeight: weight,
      letterSpacing: 0,
    );
  }
}
