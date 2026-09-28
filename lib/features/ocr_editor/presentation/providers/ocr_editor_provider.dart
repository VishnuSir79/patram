import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:patram/core/security/secure_storage.dart';
import 'package:patram/features/document_session/presentation/providers/document_session_provider.dart';
import 'package:patram/features/ocr/presentation/providers/ocr_provider.dart';
import 'package:patram/features/ocr_editor/data/datasources/ocr_editor_file_data_source.dart';
import 'package:patram/features/ocr_editor/data/repositories/android_ocr_text_export_repository.dart';
import 'package:patram/features/ocr_editor/data/repositories/local_ocr_editor_repository.dart';
import 'package:patram/features/ocr_editor/domain/entities/ocr_editable_document.dart';
import 'package:patram/features/ocr_editor/domain/repositories/ocr_editor_repository.dart';
import 'package:patram/features/ocr_editor/domain/repositories/ocr_text_export_repository.dart';
import 'package:patram/features/ocr_editor/domain/usecases/find_text.dart';
import 'package:patram/features/ocr_editor/domain/usecases/load_ocr.dart';
import 'package:patram/features/ocr_editor/domain/usecases/redo.dart';
import 'package:patram/features/ocr_editor/domain/usecases/replace_text.dart';
import 'package:patram/features/ocr_editor/domain/usecases/undo.dart';
import 'package:patram/features/ocr_editor/domain/usecases/update_text.dart';
import 'package:patram/features/ocr_editor/presentation/providers/ocr_editor_state.dart';

final ocrEditorFileDataSourceProvider = Provider<OcrEditorFileDataSource>((
  ref,
) {
  return OcrEditorFileDataSource(ref.watch(secureStorageProvider));
});

final ocrEditorRepositoryProvider = Provider<OcrEditorRepository>((ref) {
  return LocalOcrEditorRepository(
    ref.watch(ocrResultRepositoryProvider),
    ref.watch(scanSessionRepositoryProvider),
    ref.watch(ocrEditorFileDataSourceProvider),
  );
});

final ocrTextExportRepositoryProvider = Provider<OcrTextExportRepository>((
  ref,
) {
  return const AndroidOcrTextExportRepository();
});

final ocrEditorControllerProvider =
    NotifierProvider<OcrEditorController, OcrEditorState>(
      OcrEditorController.new,
    );

final class OcrEditorController extends Notifier<OcrEditorState> {
  static const _historyLimit = 100;
  static const _autosaveDelay = Duration(milliseconds: 650);

  late OcrEditorRepository _repository;
  late LoadOcr _load;
  final _updateText = const UpdateText();
  final _findText = const FindText();
  final _replaceText = const ReplaceText();
  final _undo = const Undo();
  final _redo = const Redo();
  final List<OcrEditableDocument> _undoHistory = [];
  final List<OcrEditableDocument> _redoHistory = [];
  Timer? _autosaveTimer;
  OcrEditableDocument? _latestDocument;
  Future<void> _saveTail = Future<void>.value();
  var _saveGeneration = 0;

  @override
  OcrEditorState build() {
    _repository = ref.read(ocrEditorRepositoryProvider);
    _load = LoadOcr(_repository);
    ref.onDispose(() {
      _autosaveTimer?.cancel();
      final document = _latestDocument;
      if (document != null) {
        unawaited(
          _saveTail
              .then((_) => _repository.save(document))
              .then<void>((_) {}, onError: (Object _, StackTrace _) {}),
        );
      }
    });
    return const OcrEditorState.initial();
  }

  Future<void> open(String sessionId) async {
    _autosaveTimer?.cancel();
    _undoHistory.clear();
    _redoHistory.clear();
    state = OcrEditorState(
      status: OcrEditorStatus.loading,
      document: null,
      currentPageIndex: 0,
      selection: null,
      findQuery: '',
      matches: const [],
      currentMatchIndex: -1,
      canUndo: false,
      canRedo: false,
      isSaving: false,
      failureMessage: null,
      revision: state.revision + 1,
    );
    try {
      final document = await _load(sessionId);
      _latestDocument = document;
      state = state.copyWith(
        status: OcrEditorStatus.ready,
        document: document,
        clearFailure: true,
        revision: state.revision + 1,
      );
    } on Object {
      state = state.copyWith(
        status: OcrEditorStatus.failure,
        failureMessage: 'The approved text could not be opened.',
        revision: state.revision + 1,
      );
    }
  }

  void updatePageText(String value) {
    final document = state.document;
    final page = state.currentPage;
    if (document == null || page == null || page.text == value) {
      return;
    }
    _commit(_updateText(document, page.pageId, value));
  }

  void updateTitle(String value) {
    final document = state.document;
    if (document == null || document.title == value) {
      return;
    }
    _commit(document.copyWith(title: value));
  }

  void selectPage(int index) {
    final document = state.document;
    if (document == null || index < 0 || index >= document.pages.length) {
      return;
    }
    state = state.copyWith(
      currentPageIndex: index,
      clearSelection: true,
      revision: state.revision + 1,
    );
  }

  void selectLine(int lineIndex) {
    final page = state.currentPage;
    if (page == null || lineIndex < 0 || lineIndex >= page.lines.length) {
      return;
    }
    final line = page.lines[lineIndex];
    final start = page.text.toLowerCase().indexOf(line.text.toLowerCase());
    state = state.copyWith(
      selection: OcrLineSelection(
        pageId: page.pageId,
        lineIndex: lineIndex,
        textStart: start < 0 ? 0 : start,
        textEnd: start < 0 ? 0 : start + line.text.length,
      ),
      revision: state.revision + 1,
    );
  }

  void find(String query) {
    final document = state.document;
    if (document == null) {
      return;
    }
    final matches = _findText(document, query);
    state = state.copyWith(
      findQuery: query,
      matches: matches,
      currentMatchIndex: matches.isEmpty ? -1 : 0,
      currentPageIndex: matches.isEmpty
          ? state.currentPageIndex
          : matches.first.pageIndex,
      clearSelection: true,
      revision: state.revision + 1,
    );
  }

  void moveMatch(int delta) {
    if (state.matches.isEmpty) {
      return;
    }
    final index = (state.currentMatchIndex + delta) % state.matches.length;
    final normalized = index < 0 ? index + state.matches.length : index;
    state = state.copyWith(
      currentMatchIndex: normalized,
      currentPageIndex: state.matches[normalized].pageIndex,
      clearSelection: true,
      revision: state.revision + 1,
    );
  }

  void replaceCurrent(String replacement) {
    final document = state.document;
    final match = state.currentMatch;
    if (document == null || match == null) {
      return;
    }
    _commit(_replaceText.one(document, match, replacement));
  }

  void replaceAll(String replacement) {
    final document = state.document;
    if (document == null || state.findQuery.trim().isEmpty) {
      return;
    }
    _commit(_replaceText.all(document, state.findQuery, replacement));
  }

  void undo() {
    final document = state.document;
    if (document == null || _undoHistory.isEmpty) {
      return;
    }
    final result = _undo(document, _undoHistory, _redoHistory);
    _replaceHistory(result.undo, result.redo);
    _setDocument(result.document);
  }

  void redo() {
    final document = state.document;
    if (document == null || _redoHistory.isEmpty) {
      return;
    }
    final result = _redo(document, _undoHistory, _redoHistory);
    _replaceHistory(result.undo, result.redo);
    _setDocument(result.document);
  }

  Future<bool> saveNow() async {
    _autosaveTimer?.cancel();
    final document = state.document;
    if (document == null) {
      return false;
    }
    final generation = ++_saveGeneration;
    state = state.copyWith(isSaving: true, revision: state.revision + 1);
    try {
      final operation = _saveTail.then((_) => _repository.save(document));
      _saveTail = operation.then<void>(
        (_) {},
        onError: (Object _, StackTrace _) {},
      );
      await operation;
      if (generation == _saveGeneration) {
        state = state.copyWith(
          isSaving: false,
          clearFailure: true,
          revision: state.revision + 1,
        );
      }
      return true;
    } on Object {
      if (generation == _saveGeneration) {
        state = state.copyWith(
          isSaving: false,
          failureMessage: 'Changes could not be saved. Try again.',
          revision: state.revision + 1,
        );
      }
      return false;
    }
  }

  void _commit(OcrEditableDocument updated) {
    final current = state.document;
    if (current == null) {
      return;
    }
    _undoHistory.add(current);
    if (_undoHistory.length > _historyLimit) {
      _undoHistory.removeAt(0);
    }
    _redoHistory.clear();
    _setDocument(updated);
  }

  void _setDocument(OcrEditableDocument document) {
    _latestDocument = document;
    final matches = _findText(document, state.findQuery);
    state = state.copyWith(
      document: document,
      matches: matches,
      currentMatchIndex: matches.isEmpty
          ? -1
          : state.currentMatchIndex.clamp(0, matches.length - 1),
      canUndo: _undoHistory.isNotEmpty,
      canRedo: _redoHistory.isNotEmpty,
      clearSelection: true,
      revision: state.revision + 1,
    );
    _autosaveTimer?.cancel();
    _autosaveTimer = Timer(
      _autosaveDelay,
      () => unawaited(saveNow().then<void>((_) {})),
    );
  }

  void _replaceHistory(
    List<OcrEditableDocument> undo,
    List<OcrEditableDocument> redo,
  ) {
    _undoHistory
      ..clear()
      ..addAll(undo);
    _redoHistory
      ..clear()
      ..addAll(redo);
  }
}
