import 'package:flutter/material.dart';
import 'package:patram/core/localization/patram_localizations.dart';

/// Patram's reusable search input for searchable content collections.
///
/// The field inherits its colors, typography, borders, and focus treatment
/// from the active Material theme.
class AppSearchBar extends StatelessWidget {
  /// Creates an accessible search input.
  const AppSearchBar({
    required this.hintText,
    required this.semanticLabel,
    this.controller,
    this.focusNode,
    this.onChanged,
    this.onSubmitted,
    this.onTap,
    this.enabled = true,
    this.autofocus = false,
    super.key,
  });

  /// Placeholder copy shown while the field is empty.
  final String hintText;

  /// Concise purpose announced by assistive technologies.
  final String semanticLabel;

  /// Optional controller owned and disposed by the caller.
  final TextEditingController? controller;

  /// Optional focus node owned and disposed by the caller.
  final FocusNode? focusNode;

  /// Called whenever the search query changes.
  final ValueChanged<String>? onChanged;

  /// Called when the user submits the search query.
  final ValueChanged<String>? onSubmitted;

  /// Called when the field is tapped.
  final VoidCallback? onTap;

  /// Whether the field accepts input.
  final bool enabled;

  /// Whether the field requests focus when first shown.
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      enabled: enabled,
      label: semanticLabel,
      textField: true,
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        enabled: enabled,
        autofocus: autofocus,
        autocorrect: false,
        keyboardType: TextInputType.text,
        textInputAction: TextInputAction.search,
        onChanged: onChanged,
        onSubmitted: onSubmitted,
        onTap: onTap,
        decoration: InputDecoration(
          hintText: hintText,
          prefixIcon: const Icon(Icons.search_rounded),
          suffixIcon: controller == null
              ? null
              : ValueListenableBuilder<TextEditingValue>(
                  valueListenable: controller!,
                  builder: (context, value, _) {
                    if (value.text.isEmpty) {
                      return const SizedBox.shrink();
                    }
                    return IconButton(
                      tooltip: context.patramText(
                        english: 'Clear search',
                        hindi: 'खोज हटाएँ',
                      ),
                      onPressed: () {
                        controller!.clear();
                        onChanged?.call('');
                      },
                      icon: const Icon(Icons.close_rounded),
                    );
                  },
                ),
        ),
      ),
    );
  }
}
