import 'package:patram/core/security/secure_storage.dart';
import 'package:patram/features/pdf/domain/entities/pdf_export.dart';
import 'package:patram/features/pdf/domain/repositories/pdf_recovery_repository.dart';
import 'package:patram/features/pdf/presentation/providers/pdf_export_state.dart';

final class EncryptedPdfRecoveryRepository implements PdfRecoveryRepository {
  const EncryptedPdfRecoveryRepository(this._storage);

  static const _recordId = 'recovery/pdf_v1';

  final SecureStorage _storage;

  @override
  Future<void> clear() => _storage.deleteRecord(_recordId);

  @override
  Future<PdfRecoverySnapshot?> read() async {
    final value = await _storage.readJson(_recordId);
    if (value == null) {
      return null;
    }
    final sources = <PdfPageSource>[];
    for (final raw in value['sources']! as List<dynamic>) {
      final source = raw as Map<String, dynamic>;
      final file = await _storage.materializeFile(source['assetId'] as String);
      sources.add(
        PdfPageSource(
          pageId: source['pageId'] as String,
          pageIndex: source['pageIndex'] as int,
          imageUri: file.uri,
          pixelWidth: source['pixelWidth'] as int,
          pixelHeight: source['pixelHeight'] as int,
          rotationDegrees: source['rotationDegrees'] as int,
          searchText: _decodeSearchText(
            source['searchText'] as Map<String, dynamic>?,
          ),
        ),
      );
    }
    return PdfRecoverySnapshot(
      phase: PdfExportPhase.values.byName(value['phase'] as String),
      sessionId: value['sessionId'] as String,
      configuration: _decodeConfiguration(
        value['configuration'] as Map<String, dynamic>,
      ),
      configurationLocked: value['configurationLocked'] as bool,
      fileName: value['fileName'] as String,
      sources: sources,
      completedPages: value['completedPages'] as int,
      metadata: _decodeMetadata(value['metadata'] as Map<String, dynamic>?),
    );
  }

  @override
  Future<void> save({
    required PdfExportState state,
    required String fileName,
    required List<PdfPageSource> sources,
  }) async {
    final sessionId = state.sessionId;
    if (sessionId == null || sources.isEmpty) {
      await clear();
      return;
    }
    await _storage.writeJson(_recordId, <String, Object?>{
      'schemaVersion': 1,
      'phase': state.phase.name,
      'sessionId': sessionId,
      'configuration': _encodeConfiguration(state.configuration),
      'configurationLocked': state.configurationLocked,
      'fileName': fileName,
      'completedPages': state.completedPages,
      'metadata': _encodeMetadata(state.metadata),
      'sources': sources
          .map((source) {
            final assetId = _storage.assetIdFor(source.imageUri);
            if (assetId == null) {
              throw StateError('PDF source image is not protected.');
            }
            return <String, Object?>{
              'pageId': source.pageId,
              'pageIndex': source.pageIndex,
              'assetId': assetId,
              'pixelWidth': source.pixelWidth,
              'pixelHeight': source.pixelHeight,
              'rotationDegrees': source.rotationDegrees,
              'searchText': _encodeSearchText(source.searchText),
            };
          })
          .toList(growable: false),
    });
  }

  Map<String, Object?> _encodeConfiguration(PdfExportConfiguration value) {
    return <String, Object?>{
      'paperSize': value.paperSize.name,
      'marginMillimeters': value.marginMillimeters,
      'compression': value.compression.name,
      'contentMode': value.contentMode.name,
      'customWatermark': value.customWatermark,
    };
  }

  PdfExportConfiguration _decodeConfiguration(Map<String, dynamic> value) {
    return PdfExportConfiguration(
      paperSize: PdfPaperSize.values.byName(value['paperSize'] as String),
      marginMillimeters: (value['marginMillimeters'] as num).toDouble(),
      compression: PdfCompressionPreset.values.byName(
        value['compression'] as String,
      ),
      contentMode: PdfContentMode.values.byName(value['contentMode'] as String),
      customWatermark: value['customWatermark'] as String?,
    );
  }

  Map<String, Object?>? _encodeSearchText(PdfSearchText? value) {
    if (value == null) {
      return null;
    }
    return <String, Object?>{
      'text': value.text,
      'hasExactLineMapping': value.hasExactLineMapping,
      'lines': value.lines
          .map((line) {
            final bounds = line.bounds;
            return <String, Object?>{
              'text': line.text,
              'bounds': bounds == null
                  ? null
                  : <String, double>{
                      'left': bounds.left,
                      'top': bounds.top,
                      'right': bounds.right,
                      'bottom': bounds.bottom,
                    },
            };
          })
          .toList(growable: false),
    };
  }

  PdfSearchText? _decodeSearchText(Map<String, dynamic>? value) {
    if (value == null) {
      return null;
    }
    return PdfSearchText(
      text: value['text'] as String,
      hasExactLineMapping: value['hasExactLineMapping'] as bool,
      lines: (value['lines'] as List<dynamic>)
          .map((raw) {
            final line = raw as Map<String, dynamic>;
            final bounds = line['bounds'] as Map<String, dynamic>?;
            return PdfSearchTextLine(
              text: line['text'] as String,
              bounds: bounds == null
                  ? null
                  : PdfTextBounds(
                      left: (bounds['left'] as num).toDouble(),
                      top: (bounds['top'] as num).toDouble(),
                      right: (bounds['right'] as num).toDouble(),
                      bottom: (bounds['bottom'] as num).toDouble(),
                    ),
            );
          })
          .toList(growable: false),
    );
  }

  Map<String, Object?>? _encodeMetadata(PdfExportMetadata? value) {
    if (value == null) {
      return null;
    }
    return <String, Object?>{
      'exportId': value.exportId,
      'sessionId': value.sessionId,
      'createdAt': value.createdAt.toIso8601String(),
      'updatedAt': value.updatedAt.toIso8601String(),
      'status': value.status.name,
      'configuration': _encodeConfiguration(value.configuration),
      'pageCount': value.pageCount,
      'byteSize': value.byteSize,
      'failureCode': value.failureCode,
      'handoffKind': value.handoffKind?.name,
    };
  }

  PdfExportMetadata? _decodeMetadata(Map<String, dynamic>? value) {
    if (value == null) {
      return null;
    }
    return PdfExportMetadata(
      exportId: value['exportId'] as String,
      sessionId: value['sessionId'] as String,
      createdAt: DateTime.parse(value['createdAt'] as String),
      updatedAt: DateTime.parse(value['updatedAt'] as String),
      status: PdfExportStatus.values.byName(value['status'] as String),
      configuration: _decodeConfiguration(
        value['configuration'] as Map<String, dynamic>,
      ),
      pageCount: value['pageCount'] as int,
      byteSize: value['byteSize'] as int?,
      failureCode: value['failureCode'] as String?,
      handoffKind: value['handoffKind'] == null
          ? null
          : PdfHandoffKind.values.byName(value['handoffKind'] as String),
    );
  }
}
