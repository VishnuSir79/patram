import 'package:patram/features/ocr_editor/domain/entities/ocr_editable_document.dart';

enum OcrEditorStatus { idle, loading, ready, failure }

final class OcrEditorState {
  const OcrEditorState({
    required this.status,
    required this.document,
    required this.currentPageIndex,
    required this.selection,
    required this.findQuery,
    required this.matches,
    required this.currentMatchIndex,
    required this.canUndo,
    required this.canRedo,
    required this.isSaving,
    required this.failureMessage,
    required this.revision,
  });

  const OcrEditorState.initial()
    : status = OcrEditorStatus.idle,
      document = null,
      currentPageIndex = 0,
      selection = null,
      findQuery = '',
      matches = const [],
      currentMatchIndex = -1,
      canUndo = false,
      canRedo = false,
      isSaving = false,
      failureMessage = null,
      revision = 0;

  final OcrEditorStatus status;
  final OcrEditableDocument? document;
  final int currentPageIndex;
  final OcrLineSelection? selection;
  final String findQuery;
  final List<OcrFindMatch> matches;
  final int currentMatchIndex;
  final bool canUndo;
  final bool canRedo;
  final bool isSaving;
  final String? failureMessage;
  final int revision;

  OcrEditablePage? get currentPage {
    final value = document;
    return value == null ? null : value.pages[currentPageIndex];
  }

  OcrFindMatch? get currentMatch {
    return currentMatchIndex < 0 || currentMatchIndex >= matches.length
        ? null
        : matches[currentMatchIndex];
  }

  OcrEditorState copyWith({
    OcrEditorStatus? status,
    OcrEditableDocument? document,
    int? currentPageIndex,
    OcrLineSelection? selection,
    bool clearSelection = false,
    String? findQuery,
    List<OcrFindMatch>? matches,
    int? currentMatchIndex,
    bool? canUndo,
    bool? canRedo,
    bool? isSaving,
    String? failureMessage,
    bool clearFailure = false,
    int? revision,
  }) {
    return OcrEditorState(
      status: status ?? this.status,
      document: document ?? this.document,
      currentPageIndex: currentPageIndex ?? this.currentPageIndex,
      selection: clearSelection ? null : selection ?? this.selection,
      findQuery: findQuery ?? this.findQuery,
      matches: matches ?? this.matches,
      currentMatchIndex: currentMatchIndex ?? this.currentMatchIndex,
      canUndo: canUndo ?? this.canUndo,
      canRedo: canRedo ?? this.canRedo,
      isSaving: isSaving ?? this.isSaving,
      failureMessage: clearFailure
          ? null
          : failureMessage ?? this.failureMessage,
      revision: revision ?? this.revision,
    );
  }
}
