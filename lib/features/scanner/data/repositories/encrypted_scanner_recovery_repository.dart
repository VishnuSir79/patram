import 'dart:convert';

import 'package:patram/core/security/secure_storage.dart';
import 'package:patram/features/scanner/domain/entities/captured_page.dart';
import 'package:patram/features/scanner/domain/entities/document_detection.dart';
import 'package:patram/features/scanner/domain/entities/document_geometry.dart';
import 'package:patram/features/scanner/domain/entities/prepared_page.dart';
import 'package:patram/features/scanner/domain/repositories/scanner_recovery_repository.dart';

final class EncryptedScannerRecoveryRepository
    implements ScannerRecoveryRepository {
  EncryptedScannerRecoveryRepository(this._storage, this._scope);

  final SecureStorage _storage;
  final String _scope;
  var _assetSequence = 0;

  String get _recordId => 'recovery/scanner_$_scope';

  @override
  Future<void> clear() => _storage.deleteRecord(_recordId);

  @override
  Future<PreparedPage> securePreparedPage(PreparedPage page) async {
    final prefix =
        'scanner/$_scope/${page.createdAt.microsecondsSinceEpoch}_${_assetSequence++}';
    final processed = await _protect(page.uri, '$prefix/crop');
    final originalUri = page.originalUri;
    final original = originalUri == null
        ? null
        : originalUri == page.uri
        ? processed
        : await _protect(originalUri, '$prefix/original');
    return PreparedPage(
      uri: processed.uri,
      source: page.source,
      createdAt: page.createdAt,
      imageSize: page.imageSize,
      originalUri: original?.uri,
      originalImageSize: page.originalImageSize,
      cropCorners: page.cropCorners,
      cropQuarterTurns: page.cropQuarterTurns,
    );
  }

  @override
  Future<CropReviewDraft> secureCropDraft(CropReviewDraft draft) async {
    final prefix =
        'scanner/$_scope/crop_${draft.original.createdAt.microsecondsSinceEpoch}';
    final original = await _protect(draft.original.uri, '$prefix/original');
    final automatic = draft.automaticCrop.uri == draft.original.uri
        ? original
        : await _protect(draft.automaticCrop.uri, '$prefix/automatic');
    return CropReviewDraft(
      original: CapturedPage(
        uri: original.uri,
        source: draft.original.source,
        createdAt: draft.original.createdAt,
      ),
      analysis: draft.analysis,
      corners: draft.corners,
      automaticCrop: PreparedPage(
        uri: automatic.uri,
        source: draft.automaticCrop.source,
        createdAt: draft.automaticCrop.createdAt,
        imageSize: draft.automaticCrop.imageSize,
        originalUri: draft.automaticCrop.originalUri,
        originalImageSize: draft.automaticCrop.originalImageSize,
        cropCorners: draft.automaticCrop.cropCorners,
        cropQuarterTurns: draft.automaticCrop.cropQuarterTurns,
      ),
      quarterTurns: draft.quarterTurns,
      wasManuallyAdjusted: draft.wasManuallyAdjusted,
    );
  }

  @override
  Future<ScannerRecoverySnapshot?> read({required int maximumPages}) async {
    final value = await _storage.readJson(_recordId);
    if (value == null) {
      return null;
    }
    final pages = <PreparedPage>[];
    for (final raw in value['pages']! as List<dynamic>) {
      pages.add(await _decodePrepared(raw as Map<String, dynamic>));
    }
    final storedLimit =
        value['maximumPages'] as int? ?? ScanBatch.absoluteMaximumPages;
    final recoveredLimit =
        storedLimit > 0 && storedLimit <= ScanBatch.unlimitedMaximumPages
        ? storedLimit
        : ScanBatch.absoluteMaximumPages;
    final effectiveLimit = maximumPages == ScanBatch.unlimitedMaximumPages
        ? recoveredLimit < pages.length
              ? pages.length
              : recoveredLimit
        : pages.length > maximumPages
        ? pages.length
        : maximumPages;
    return ScannerRecoverySnapshot(
      batch: ScanBatch(pages: pages, maximumPages: effectiveLimit),
      cropDraft: await _decodeCropDraft(
        value['cropDraft'] as Map<String, dynamic>?,
      ),
    );
  }

  @override
  Future<void> save(ScannerRecoverySnapshot snapshot) async {
    await _storage.writeJson(_recordId, <String, Object?>{
      'schemaVersion': 1,
      'maximumPages': snapshot.batch.maximumPages,
      'pages': snapshot.batch.pages
          .map(_encodePrepared)
          .toList(growable: false),
      'cropDraft': _encodeCropDraft(snapshot.cropDraft),
    });
  }

  Future<SecureFile> _protect(Uri uri, String assetId) {
    final existing = _storage.assetIdFor(uri);
    if (existing != null) {
      return Future.value(SecureFile(assetId: existing, uri: uri));
    }
    return _storage.protectFile(source: uri, assetId: assetId);
  }

  Map<String, Object?> _encodePrepared(PreparedPage page) {
    return <String, Object?>{
      'assetId': _requireAssetId(page.uri),
      'source': page.source.name,
      'createdAt': page.createdAt.toIso8601String(),
      'width': page.imageSize.width,
      'height': page.imageSize.height,
      'originalAssetId': page.originalUri == null
          ? null
          : _requireAssetId(page.originalUri!),
      'originalWidth': page.originalImageSize?.width,
      'originalHeight': page.originalImageSize?.height,
      'corners': _encodeCorners(page.cropCorners),
      'quarterTurns': page.cropQuarterTurns,
    };
  }

  Future<PreparedPage> _decodePrepared(Map<String, dynamic> value) async {
    final processed = await _storage.materializeFile(
      value['assetId'] as String,
    );
    final originalId = value['originalAssetId'] as String?;
    final original = originalId == null
        ? null
        : originalId == processed.assetId
        ? processed
        : await _storage.materializeFile(originalId);
    return PreparedPage(
      uri: processed.uri,
      source: CapturedPageSource.values.byName(value['source'] as String),
      createdAt: DateTime.parse(value['createdAt'] as String),
      imageSize: DocumentImageSize(
        width: value['width'] as int,
        height: value['height'] as int,
      ),
      originalUri: original?.uri,
      originalImageSize: value['originalWidth'] == null
          ? null
          : DocumentImageSize(
              width: value['originalWidth'] as int,
              height: value['originalHeight'] as int,
            ),
      cropCorners: _decodeCorners(value['corners'] as List<dynamic>?),
      cropQuarterTurns: value['quarterTurns'] as int,
    );
  }

  Map<String, Object?>? _encodeCropDraft(CropReviewDraft? draft) {
    if (draft == null) {
      return null;
    }
    return <String, Object?>{
      'originalAssetId': _requireAssetId(draft.original.uri),
      'source': draft.original.source.name,
      'createdAt': draft.original.createdAt.toIso8601String(),
      'width': draft.analysis.imageSize.width,
      'height': draft.analysis.imageSize.height,
      'preview': base64Encode(draft.analysis.previewBytes),
      'detectionCorners': _encodeCorners(draft.analysis.detection.corners),
      'confidence': draft.analysis.detection.confidence,
      'observedAt': draft.analysis.detection.observedAt.toIso8601String(),
      'automatic': _encodePrepared(draft.automaticCrop),
      'corners': _encodeCorners(draft.corners),
      'quarterTurns': draft.quarterTurns,
      'wasManuallyAdjusted': draft.wasManuallyAdjusted,
    };
  }

  Future<CropReviewDraft?> _decodeCropDraft(Map<String, dynamic>? value) async {
    if (value == null) {
      return null;
    }
    final original = await _storage.materializeFile(
      value['originalAssetId'] as String,
    );
    return CropReviewDraft(
      original: CapturedPage(
        uri: original.uri,
        source: CapturedPageSource.values.byName(value['source'] as String),
        createdAt: DateTime.parse(value['createdAt'] as String),
      ),
      analysis: DetectedDocument(
        detection: DocumentDetection(
          corners: _decodeCorners(value['detectionCorners'] as List<dynamic>)!,
          confidence: (value['confidence'] as num).toDouble(),
          observedAt: DateTime.parse(value['observedAt'] as String),
        ),
        imageSize: DocumentImageSize(
          width: value['width'] as int,
          height: value['height'] as int,
        ),
        previewBytes: base64Decode(value['preview'] as String),
      ),
      corners: _decodeCorners(value['corners'] as List<dynamic>)!,
      automaticCrop: await _decodePrepared(
        value['automatic'] as Map<String, dynamic>,
      ),
      quarterTurns: value['quarterTurns'] as int,
      wasManuallyAdjusted: value['wasManuallyAdjusted'] as bool,
    );
  }

  List<Map<String, double>>? _encodeCorners(DocumentCorners? corners) {
    return corners?.points
        .map((point) => <String, double>{'x': point.x, 'y': point.y})
        .toList(growable: false);
  }

  DocumentCorners? _decodeCorners(List<dynamic>? value) {
    if (value == null) {
      return null;
    }
    final points = value
        .map((raw) {
          final point = raw as Map<String, dynamic>;
          return NormalizedPoint(
            x: (point['x'] as num).toDouble(),
            y: (point['y'] as num).toDouble(),
          );
        })
        .toList(growable: false);
    return DocumentCorners(
      topLeft: points[0],
      topRight: points[1],
      bottomRight: points[2],
      bottomLeft: points[3],
    );
  }

  String _requireAssetId(Uri uri) {
    final value = _storage.assetIdFor(uri);
    if (value == null) {
      throw StateError('Scanner recovery image is not protected.');
    }
    return value;
  }
}
