import 'package:flutter/widgets.dart';

/// Selects Patram-owned English or Hindi copy from the resolved app locale.
extension PatramLocalizations on BuildContext {
  String patramText({required String english, required String hindi}) {
    return Localizations.localeOf(this).languageCode == 'hi' ? hindi : english;
  }
}
