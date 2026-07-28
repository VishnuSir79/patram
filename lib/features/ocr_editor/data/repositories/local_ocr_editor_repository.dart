import 'package:patram/features/document_session/domain/repositories/scan_session_repository.dart';
import 'package:patram/features/ocr/domain/repositories/ocr_result_repository.dart';
import 'package:patram/features/ocr_editor/data/datasources/ocr_editor_file_data_source.dart';
import 'package:patram/features/ocr_editor/domain/entities/ocr_editable_document.dart';
import 'package:patram/features/ocr_editor/domain/repositories/ocr_editor_repository.dart';

final class LocalOcrEditorRepository implements OcrEditorRepository {
  const LocalOcrEditorRepository(this._ocrResults, this._sessions, this._files);

  final OcrResultRepository _ocrResults;
  final ScanSessionRepository _sessions;
  final OcrEditorFileDataSource _files;

  @override
  Future<OcrEditableDocument> load(String sessionId) async {
    final source = _ocrResults.read(sessionId);
    final session = _sessions.readActive();
    if (source == null || session == null || session.sessionId != sessionId) {
      throw StateError('Approved OCR and scan pages are unavailable.');
    }
    final stored = await _files.read(sessionId);
    final storedPages = stored?['pages'];
    final edits = storedPages is Map<String, dynamic>
        ? storedPages
        : const <String, dynamic>{};
    final pages = source.orderedPages
        .map((ocrPage) {
          final sessionPage = session.pages[ocrPage.pageIndex];
          final storedText = edits[ocrPage.pageId];
          return OcrEditablePage(
            pageId: ocrPage.pageId,
            pageIndex: ocrPage.pageIndex,
            image: sessionPage.currentPreviewImage,
            rotationQuarterTurns: sessionPage.rotationMetadata.quarterTurns,
            sourceText: ocrPage.sourceText,
            text: storedText is String ? storedText : ocrPage.editableText,
            lines: ocrPage.lines,
          );
        })
        .toList(growable: false);
    final title = stored?['title'];
    return OcrEditableDocument(
      sessionId: sessionId,
      createdAt: source.sessionCreatedAt,
      title: title is String && title.trim().isNotEmpty
          ? title
          : _suggestTitle(pages),
      pages: pages,
    );
  }

  @override
  Future<void> save(OcrEditableDocument document) async {
    var source = _ocrResults.read(document.sessionId);
    if (source == null) {
      throw StateError('Source OCR is unavailable.');
    }
    for (final page in document.pages) {
      source = source!.withEditableText(page.pageId, page.text);
    }
    _ocrResults.save(source!);
    await _files.write(document.sessionId, <String, Object?>{
      'schemaVersion': 1,
      'title': document.title.trim(),
      'pages': <String, String>{
        for (final page in document.pages) page.pageId: page.text,
      },
    });
  }
}

String _suggestTitle(List<OcrEditablePage> pages) {
  for (final page in pages) {
    for (final line in page.text.split(RegExp(r'[\r\n]+'))) {
      final value = line.trim();
      if (value.isNotEmpty) {
        return value.length <= 60 ? value : '${value.substring(0, 57)}…';
      }
    }
  }
  return 'Scanned Document';
}
