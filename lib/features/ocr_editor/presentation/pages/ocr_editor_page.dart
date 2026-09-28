import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:patram/app/theme/radius.dart';
import 'package:patram/app/theme/spacing.dart';
import 'package:patram/core/localization/patram_localizations.dart';
import 'package:patram/core/widgets/error_view.dart';
import 'package:patram/core/widgets/loading_view.dart';
import 'package:patram/core/widgets/patram_app_bar.dart';
import 'package:patram/core/widgets/patram_scaffold.dart';
import 'package:patram/core/widgets/primary_button.dart';
import 'package:patram/core/widgets/secondary_button.dart';
import 'package:patram/features/ocr_editor/domain/entities/ocr_editable_document.dart';
import 'package:patram/features/ocr_editor/presentation/providers/ocr_editor_provider.dart';
import 'package:patram/features/ocr_editor/presentation/providers/ocr_editor_state.dart';
import 'package:patram/features/ocr_editor/presentation/widgets/ocr_find_replace_bar.dart';
import 'package:patram/features/ocr_editor/presentation/widgets/ocr_image_line_overlay.dart';

/// Reviewable image/text split editor for existing OCR output.
class OcrEditorPage extends ConsumerStatefulWidget {
  const OcrEditorPage({
    required this.sessionId,
    required this.onSaveToLibrary,
    required this.onCreatePdf,
    super.key,
  });

  final String sessionId;
  final Future<void> Function(OcrEditableDocument document) onSaveToLibrary;
  final VoidCallback onCreatePdf;

  @override
  ConsumerState<OcrEditorPage> createState() => _OcrEditorPageState();
}

class _OcrEditorPageState extends ConsumerState<OcrEditorPage> {
  final _textController = TextEditingController();
  final _titleController = TextEditingController();
  final _textFocusNode = FocusNode();
  String? _pageId;
  String? _matchKey;
  var _savingToLibrary = false;

  @override
  void initState() {
    super.initState();
    Future<void>.microtask(() {
      return ref
          .read(ocrEditorControllerProvider.notifier)
          .open(widget.sessionId);
    });
  }

  @override
  void dispose() {
    _textController.dispose();
    _titleController.dispose();
    _textFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(ocrEditorControllerProvider);
    final controller = ref.read(ocrEditorControllerProvider.notifier);
    final document = state.document;
    final page = state.currentPage;
    if (document != null && page != null) {
      _synchronizeControllers(state, document, page);
    }
    return PatramScaffold(
      constrainBody: false,
      contentPadding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.md,
        AppSpacing.md,
      ),
      appBar: PatramAppBar(
        title: context.patramText(
          english: 'Review Text',
          hindi: 'पाठ की समीक्षा',
        ),
        actions: [
          IconButton(
            tooltip: context.patramText(english: 'Undo', hindi: 'पूर्ववत करें'),
            onPressed: state.canUndo ? controller.undo : null,
            icon: const Icon(Icons.undo_rounded),
          ),
          IconButton(
            tooltip: context.patramText(english: 'Redo', hindi: 'फिर से करें'),
            onPressed: state.canRedo ? controller.redo : null,
            icon: const Icon(Icons.redo_rounded),
          ),
          if (document != null && page != null)
            PopupMenuButton<_OcrTextAction>(
              tooltip: context.patramText(
                english: 'Text actions',
                hindi: 'पाठ विकल्प',
              ),
              onSelected: (action) =>
                  unawaited(_performTextAction(action, document, page)),
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: _OcrTextAction.copyPage,
                  child: Text(
                    context.patramText(
                      english: 'Copy this page',
                      hindi: 'यह पृष्ठ कॉपी करें',
                    ),
                  ),
                ),
                PopupMenuItem(
                  value: _OcrTextAction.copyDocument,
                  child: Text(
                    context.patramText(
                      english: 'Copy all text',
                      hindi: 'पूरा पाठ कॉपी करें',
                    ),
                  ),
                ),
                PopupMenuItem(
                  value: _OcrTextAction.shareDocument,
                  child: Text(
                    context.patramText(
                      english: 'Share all text',
                      hindi: 'पूरा पाठ साझा करें',
                    ),
                  ),
                ),
              ],
              icon: const Icon(Icons.more_vert_rounded),
            ),
        ],
      ),
      bottomNavigationBar: document == null
          ? null
          : _BottomActions(
              saving: _savingToLibrary,
              onSave: () => _saveToLibrary(controller, document),
              onPdf: () => _createPdf(controller),
            ),
      body: switch (state.status) {
        OcrEditorStatus.idle || OcrEditorStatus.loading => LoadingView(
          message: context.patramText(
            english: 'Opening recognized text…',
            hindi: 'पहचाना गया पाठ खोला जा रहा है…',
          ),
        ),
        OcrEditorStatus.failure => ErrorView(
          title: context.patramText(
            english: 'Text is unavailable',
            hindi: 'पाठ उपलब्ध नहीं है',
          ),
          message:
              state.failureMessage ?? 'Return to recognition and try again.',
          retryLabel: context.patramText(
            english: 'Try Again',
            hindi: 'फिर प्रयास करें',
          ),
          onRetry: () => unawaited(controller.open(widget.sessionId)),
        ),
        OcrEditorStatus.ready when document != null && page != null => Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _titleController,
                    onChanged: controller.updateTitle,
                    maxLength: 100,
                    decoration: InputDecoration(
                      labelText: context.patramText(
                        english: 'Document title',
                        hindi: 'दस्तावेज़ शीर्षक',
                      ),
                      counterText: '',
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Semantics(
                  liveRegion: true,
                  label: state.isSaving
                      ? context.patramText(
                          english: 'Saving changes',
                          hindi: 'बदलाव सहेजे जा रहे हैं',
                        )
                      : context.patramText(
                          english: 'Changes saved',
                          hindi: 'बदलाव सहेज दिए गए',
                        ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        state.isSaving
                            ? Icons.sync_rounded
                            : Icons.cloud_done_outlined,
                        size: AppSpacing.lg,
                      ),
                      const SizedBox(width: AppSpacing.xxs),
                      Text(
                        state.isSaving
                            ? context.patramText(
                                english: 'Saving',
                                hindi: 'सहेजा जा रहा है',
                              )
                            : context.patramText(
                                english: 'Saved',
                                hindi: 'सहेजा गया',
                              ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (state.failureMessage case final message?)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xs),
                child: Text(
                  message,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            const SizedBox(height: AppSpacing.sm),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final image = RepaintBoundary(
                    child: OcrImageLineOverlay(
                      page: page,
                      selection: state.selection,
                      onLineSelected: (index) {
                        controller.selectLine(index);
                        final line = page.lines[index].text;
                        final start = page.text.toLowerCase().indexOf(
                          line.toLowerCase(),
                        );
                        if (start >= 0) {
                          _textController.selection = TextSelection(
                            baseOffset: start,
                            extentOffset: start + line.length,
                          );
                          _textFocusNode.requestFocus();
                        }
                      },
                    ),
                  );
                  final editor = _TextEditor(
                    controller: _textController,
                    focusNode: _textFocusNode,
                    state: state,
                    onChanged: controller.updatePageText,
                    onFind: controller.find,
                    onPrevious: () => controller.moveMatch(-1),
                    onNext: () => controller.moveMatch(1),
                    onReplace: controller.replaceCurrent,
                    onReplaceAll: controller.replaceAll,
                  );
                  if (constraints.maxWidth >= 840) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: image),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(child: editor),
                      ],
                    );
                  }
                  return Column(
                    children: [
                      Expanded(flex: 4, child: image),
                      const SizedBox(height: AppSpacing.sm),
                      Expanded(flex: 6, child: editor),
                    ],
                  );
                },
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            _PageNavigation(
              pageIndex: state.currentPageIndex,
              pageCount: document.pages.length,
              onChanged: controller.selectPage,
            ),
          ],
        ),
        OcrEditorStatus.ready => ErrorView(
          title: context.patramText(
            english: 'Text is unavailable',
            hindi: 'पाठ उपलब्ध नहीं है',
          ),
          message: context.patramText(
            english: 'The recognized document contains no editable pages.',
            hindi: 'पहचाने गए दस्तावेज़ में कोई संपादन योग्य पृष्ठ नहीं है।',
          ),
        ),
      },
    );
  }

  void _synchronizeControllers(
    OcrEditorState state,
    OcrEditableDocument document,
    OcrEditablePage page,
  ) {
    if (_titleController.text != document.title) {
      final selection = _titleController.selection;
      _titleController.value = TextEditingValue(
        text: document.title,
        selection: selection.isValid && selection.end <= document.title.length
            ? selection
            : TextSelection.collapsed(offset: document.title.length),
      );
    }
    if (_pageId != page.pageId || _textController.text != page.text) {
      _pageId = page.pageId;
      final selection = _textController.selection;
      _textController.value = TextEditingValue(
        text: page.text,
        selection: selection.isValid && selection.end <= page.text.length
            ? selection
            : TextSelection.collapsed(offset: page.text.length),
      );
    }
    final match = state.currentMatch;
    final key = match == null
        ? null
        : '${match.pageId}:${match.start}:${match.end}:${state.currentMatchIndex}';
    if (key != null && key != _matchKey && match!.pageId == page.pageId) {
      _matchKey = key;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && match.end <= _textController.text.length) {
          _textController.selection = TextSelection(
            baseOffset: match.start,
            extentOffset: match.end,
          );
        }
      });
    }
  }

  Future<void> _saveToLibrary(
    OcrEditorController controller,
    OcrEditableDocument document,
  ) async {
    if (_savingToLibrary || document.title.trim().isEmpty) {
      return;
    }
    setState(() => _savingToLibrary = true);
    final saved = await controller.saveNow();
    if (!mounted) {
      return;
    }
    if (!saved) {
      setState(() => _savingToLibrary = false);
      return;
    }
    await widget.onSaveToLibrary(
      ref.read(ocrEditorControllerProvider).document!,
    );
    if (mounted) {
      setState(() => _savingToLibrary = false);
    }
  }

  Future<void> _createPdf(OcrEditorController controller) async {
    final saved = await controller.saveNow();
    if (mounted && saved) {
      widget.onCreatePdf();
    }
  }

  Future<void> _performTextAction(
    _OcrTextAction action,
    OcrEditableDocument document,
    OcrEditablePage page,
  ) async {
    final allText = document.pages
        .map((editablePage) => editablePage.text.trim())
        .where((text) => text.isNotEmpty)
        .join('\n\n');
    try {
      switch (action) {
        case _OcrTextAction.copyPage:
          await Clipboard.setData(ClipboardData(text: page.text));
        case _OcrTextAction.copyDocument:
          await Clipboard.setData(ClipboardData(text: allText));
        case _OcrTextAction.shareDocument:
          await ref
              .read(ocrTextExportRepositoryProvider)
              .shareText(title: document.title, text: allText);
      }
      if (!mounted || action == _OcrTextAction.shareDocument) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.patramText(
              english: action == _OcrTextAction.copyPage
                  ? 'Page text copied.'
                  : 'Document text copied.',
              hindi: action == _OcrTextAction.copyPage
                  ? 'पृष्ठ का पाठ कॉपी हो गया।'
                  : 'दस्तावेज़ का पाठ कॉपी हो गया।',
            ),
          ),
        ),
      );
    } on Object {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.patramText(
              english: 'The text could not be handed off.',
              hindi: 'पाठ साझा नहीं किया जा सका।',
            ),
          ),
        ),
      );
    }
  }
}

enum _OcrTextAction { copyPage, copyDocument, shareDocument }

class _TextEditor extends StatelessWidget {
  const _TextEditor({
    required this.controller,
    required this.focusNode,
    required this.state,
    required this.onChanged,
    required this.onFind,
    required this.onPrevious,
    required this.onNext,
    required this.onReplace,
    required this.onReplaceAll,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final OcrEditorState state;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onFind;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final ValueChanged<String> onReplace;
  final ValueChanged<String> onReplaceAll;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppRadius.panel),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Column(
          children: [
            OcrFindReplaceBar(
              query: state.findQuery,
              matchIndex: state.currentMatchIndex,
              matchCount: state.matches.length,
              onFind: onFind,
              onPrevious: onPrevious,
              onNext: onNext,
              onReplace: onReplace,
              onReplaceAll: onReplaceAll,
            ),
            const SizedBox(height: AppSpacing.xs),
            Expanded(
              child: TextField(
                controller: controller,
                focusNode: focusNode,
                onChanged: onChanged,
                expands: true,
                maxLines: null,
                minLines: null,
                textAlignVertical: TextAlignVertical.top,
                keyboardType: TextInputType.multiline,
                style: Theme.of(
                  context,
                ).textTheme.bodyLarge?.copyWith(height: 1.55),
                decoration: InputDecoration(
                  labelText: context.patramText(
                    english: 'Editable text',
                    hindi: 'संपादन योग्य पाठ',
                  ),
                  alignLabelWithHint: true,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PageNavigation extends StatelessWidget {
  const _PageNavigation({
    required this.pageIndex,
    required this.pageCount,
    required this.onChanged,
  });

  final int pageIndex;
  final int pageCount;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(
          tooltip: context.patramText(
            english: 'Previous page',
            hindi: 'पिछला पृष्ठ',
          ),
          onPressed: pageIndex > 0 ? () => onChanged(pageIndex - 1) : null,
          icon: const Icon(Icons.chevron_left_rounded),
        ),
        Semantics(
          liveRegion: true,
          label: context.patramText(
            english: 'Page ${pageIndex + 1} of $pageCount',
            hindi: 'पृष्ठ ${pageIndex + 1}, कुल $pageCount',
          ),
          child: Text(
            context.patramText(
              english: 'Page ${pageIndex + 1} of $pageCount',
              hindi: 'पृष्ठ ${pageIndex + 1} / $pageCount',
            ),
          ),
        ),
        IconButton(
          tooltip: context.patramText(
            english: 'Next page',
            hindi: 'अगला पृष्ठ',
          ),
          onPressed: pageIndex < pageCount - 1
              ? () => onChanged(pageIndex + 1)
              : null,
          icon: const Icon(Icons.chevron_right_rounded),
        ),
      ],
    );
  }
}

class _BottomActions extends StatelessWidget {
  const _BottomActions({
    required this.saving,
    required this.onSave,
    required this.onPdf,
  });

  final bool saving;
  final VoidCallback onSave;
  final VoidCallback onPdf;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.surface,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              Expanded(
                child: SecondaryButton(
                  label: context.patramText(
                    english: 'Create PDF',
                    hindi: 'PDF बनाएँ',
                  ),
                  icon: Icons.picture_as_pdf_outlined,
                  onPressed: saving ? null : onPdf,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: PrimaryButton(
                  label: context.patramText(
                    english: 'Save to Library',
                    hindi: 'लाइब्रेरी में सहेजें',
                  ),
                  icon: Icons.save_outlined,
                  isLoading: saving,
                  onPressed: onSave,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
