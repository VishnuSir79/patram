import 'package:flutter/material.dart';
import 'package:patram/app/theme/spacing.dart';
import 'package:patram/core/localization/patram_localizations.dart';

/// Compact find-and-replace controls with keyboard-friendly actions.
class OcrFindReplaceBar extends StatefulWidget {
  const OcrFindReplaceBar({
    required this.query,
    required this.matchIndex,
    required this.matchCount,
    required this.onFind,
    required this.onPrevious,
    required this.onNext,
    required this.onReplace,
    required this.onReplaceAll,
    super.key,
  });

  final String query;
  final int matchIndex;
  final int matchCount;
  final ValueChanged<String> onFind;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final ValueChanged<String> onReplace;
  final ValueChanged<String> onReplaceAll;

  @override
  State<OcrFindReplaceBar> createState() => _OcrFindReplaceBarState();
}

class _OcrFindReplaceBarState extends State<OcrFindReplaceBar> {
  late final TextEditingController _findController;
  final _replaceController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _findController = TextEditingController(text: widget.query);
  }

  @override
  void didUpdateWidget(covariant OcrFindReplaceBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.query != _findController.text) {
      _findController.text = widget.query;
    }
  }

  @override
  void dispose() {
    _findController.dispose();
    _replaceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hasMatches = widget.matchCount > 0;
    final count = hasMatches
        ? '${widget.matchIndex + 1}/${widget.matchCount}'
        : '0';
    return Column(
      children: [
        TextField(
          controller: _findController,
          onChanged: widget.onFind,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            labelText: context.patramText(english: 'Find', hindi: 'खोजें'),
            prefixIcon: const Icon(Icons.search_rounded),
            suffixText: count,
            suffixIcon: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: context.patramText(
                    english: 'Previous match',
                    hindi: 'पिछला मिलान',
                  ),
                  onPressed: hasMatches ? widget.onPrevious : null,
                  icon: const Icon(Icons.keyboard_arrow_up_rounded),
                ),
                IconButton(
                  tooltip: context.patramText(
                    english: 'Next match',
                    hindi: 'अगला मिलान',
                  ),
                  onPressed: hasMatches ? widget.onNext : null,
                  icon: const Icon(Icons.keyboard_arrow_down_rounded),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _replaceController,
                decoration: InputDecoration(
                  labelText: context.patramText(
                    english: 'Replace with',
                    hindi: 'इससे बदलें',
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            TextButton(
              onPressed: hasMatches
                  ? () => widget.onReplace(_replaceController.text)
                  : null,
              child: Text(
                context.patramText(english: 'Replace', hindi: 'बदलें'),
              ),
            ),
            TextButton(
              onPressed: hasMatches
                  ? () => widget.onReplaceAll(_replaceController.text)
                  : null,
              child: Text(context.patramText(english: 'All', hindi: 'सभी')),
            ),
          ],
        ),
      ],
    );
  }
}
