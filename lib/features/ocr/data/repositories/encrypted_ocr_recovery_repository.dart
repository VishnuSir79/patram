import 'package:patram/core/security/secure_storage.dart';
import 'package:patram/features/ocr/domain/entities/ocr_document.dart';
import 'package:patram/features/ocr/domain/entities/ocr_failure.dart';
import 'package:patram/features/ocr/domain/repositories/ocr_recovery_repository.dart';
import 'package:patram/features/ocr/presentation/providers/ocr_state.dart';

final class EncryptedOcrRecoveryRepository implements OcrRecoveryRepository {
  const EncryptedOcrRecoveryRepository(this._storage);

  static const _recordId = 'recovery/ocr_v1';

  final SecureStorage _storage;

  @override
  Future<void> clear() => _storage.deleteRecord(_recordId);

  @override
  Future<OcrRecoverySnapshot?> read() async {
    final value = await _storage.readJson(_recordId);
    if (value == null) {
      return null;
    }
    final document = _decodeDocument(value['document'] as Map<String, dynamic>);
    final sources = <OcrRecoverySource>[];
    for (final raw in value['sources']! as List<dynamic>) {
      final source = raw as Map<String, dynamic>;
      final file = await _storage.materializeFile(source['assetId'] as String);
      sources.add(
        OcrRecoverySource(
          pageId: source['pageId'] as String,
          pageIndex: source['pageIndex'] as int,
          imageUri: file.uri,
          rotationDegrees: source['rotationDegrees'] as int,
        ),
      );
    }
    final issues = (value['issues'] as List<dynamic>)
        .map((raw) {
          final issue = raw as Map<String, dynamic>;
          return OcrPageIssue(
            pageId: issue['pageId'] as String,
            pageIndex: issue['pageIndex'] as int,
            failure: OcrFailure(
              kind: OcrFailureKind.values.byName(
                issue['failureKind'] as String,
              ),
              code: issue['failureCode'] as String,
              pageId: issue['pageId'] as String,
            ),
          );
        })
        .toList(growable: false);
    return OcrRecoverySnapshot(
      state: OcrState(
        status: OcrQueueStatus.values.byName(value['status'] as String),
        document: document,
        totalPages: value['totalPages'] as int,
        completedPages: value['completedPages'] as int,
        currentPageIndex: null,
        currentPageId: null,
        issues: issues,
        revision: 0,
      ),
      sources: sources,
    );
  }

  @override
  Future<void> save(OcrState state, List<OcrRecoverySource> sources) async {
    final document = state.document;
    if (document == null) {
      await clear();
      return;
    }
    await _storage.writeJson(_recordId, <String, Object?>{
      'schemaVersion': 1,
      'status': state.status.name,
      'totalPages': state.totalPages,
      'completedPages': state.completedPages,
      'document': _encodeDocument(document),
      'sources': sources
          .map((source) {
            final assetId = _storage.assetIdFor(source.imageUri);
            if (assetId == null) {
              throw StateError('OCR source image is not protected.');
            }
            return <String, Object?>{
              'pageId': source.pageId,
              'pageIndex': source.pageIndex,
              'assetId': assetId,
              'rotationDegrees': source.rotationDegrees,
            };
          })
          .toList(growable: false),
      'issues': state.issues
          .map(
            (issue) => <String, Object?>{
              'pageId': issue.pageId,
              'pageIndex': issue.pageIndex,
              'failureKind': issue.failure.kind.name,
              'failureCode': issue.failure.code,
            },
          )
          .toList(growable: false),
    });
  }

  Map<String, Object?> _encodeDocument(OcrDocument document) {
    return <String, Object?>{
      'sessionId': document.sessionId,
      'sessionCreatedAt': document.sessionCreatedAt.toIso8601String(),
      'pageOrder': document.pageOrder,
      'pages': document.pages.values.map(_encodePage).toList(growable: false),
    };
  }

  OcrDocument _decodeDocument(Map<String, dynamic> value) {
    final pages = <String, OcrPageText>{};
    for (final raw in value['pages'] as List<dynamic>) {
      final page = _decodePage(raw as Map<String, dynamic>);
      pages[page.pageId] = page;
    }
    return OcrDocument(
      sessionId: value['sessionId'] as String,
      sessionCreatedAt: DateTime.parse(value['sessionCreatedAt'] as String),
      pageOrder: (value['pageOrder'] as List<dynamic>).cast<String>(),
      pages: pages,
    );
  }

  Map<String, Object?> _encodePage(OcrPageText page) {
    return <String, Object?>{
      'pageId': page.pageId,
      'pageIndex': page.pageIndex,
      'sourceText': page.sourceText,
      'editableText': page.editableText,
      'detectedLanguages': page.detectedLanguages.toList(growable: false),
      'script': page.script.name,
      'confidence': page.confidence,
      'engineVersion': page.engineVersion,
      'recognizedAt': page.recognizedAt.toIso8601String(),
      'lines': page.lines
          .map((line) {
            final box = line.boundingBox;
            return <String, Object?>{
              'text': line.text,
              'confidence': line.confidence,
              'languageTag': line.languageTag,
              'box': box == null
                  ? null
                  : <String, double>{
                      'left': box.left,
                      'top': box.top,
                      'right': box.right,
                      'bottom': box.bottom,
                    },
            };
          })
          .toList(growable: false),
    };
  }

  OcrPageText _decodePage(Map<String, dynamic> value) {
    return OcrPageText(
      pageId: value['pageId'] as String,
      pageIndex: value['pageIndex'] as int,
      sourceText: value['sourceText'] as String,
      editableText: value['editableText'] as String,
      lines: (value['lines'] as List<dynamic>)
          .map((raw) {
            final line = raw as Map<String, dynamic>;
            final box = line['box'] as Map<String, dynamic>?;
            return OcrTextLine(
              text: line['text'] as String,
              boundingBox: box == null
                  ? null
                  : OcrBoundingBox(
                      left: (box['left'] as num).toDouble(),
                      top: (box['top'] as num).toDouble(),
                      right: (box['right'] as num).toDouble(),
                      bottom: (box['bottom'] as num).toDouble(),
                    ),
              confidence: (line['confidence'] as num?)?.toDouble(),
              languageTag: line['languageTag'] as String?,
            );
          })
          .toList(growable: false),
      detectedLanguages: (value['detectedLanguages'] as List<dynamic>)
          .cast<String>()
          .toSet(),
      script: OcrScript.values.byName(value['script'] as String),
      confidence: (value['confidence'] as num?)?.toDouble(),
      engineVersion: value['engineVersion'] as String,
      recognizedAt: DateTime.parse(value['recognizedAt'] as String),
    );
  }
}
