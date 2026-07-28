import 'package:patram/core/security/secure_storage.dart';
import 'package:patram/features/document_session/domain/entities/scan_session.dart';
import 'package:patram/features/document_session/domain/entities/session_image.dart';
import 'package:patram/features/document_session/domain/entities/session_page.dart';
import 'package:patram/features/document_session/domain/repositories/scan_session_recovery_repository.dart';

final class EncryptedScanSessionRecoveryRepository
    implements ScanSessionRecoveryRepository {
  const EncryptedScanSessionRecoveryRepository(this._storage);

  static const _recordId = 'recovery/scan_session_v1';

  final SecureStorage _storage;

  @override
  Future<ScanSession> secureImages(ScanSession session) async {
    final securedBySource = <Uri, SecureFile>{};

    Future<SessionImageReference> secure(
      SessionImageReference image,
      String assetId,
    ) async {
      final existingId = _storage.assetIdFor(image.uri);
      if (existingId != null) {
        return image;
      }
      final cached = securedBySource[image.uri];
      if (cached != null) {
        return SessionImageReference(
          uri: cached.uri,
          width: image.width,
          height: image.height,
        );
      }
      final protected = await _storage.protectFile(
        source: image.uri,
        assetId: assetId,
      );
      securedBySource[image.uri] = protected;
      return SessionImageReference(
        uri: protected.uri,
        width: image.width,
        height: image.height,
      );
    }

    final pages = <SessionPage>[];
    for (final page in session.pages) {
      final prefix = 'sessions/${session.sessionId}/${page.pageId}';
      final original = await secure(page.originalImage, '$prefix/original');
      final processed = page.processedImage == null
          ? null
          : await secure(page.processedImage!, '$prefix/crop');
      final output = page.enhancementMetadata.outputImage == null
          ? null
          : await secure(
              page.enhancementMetadata.outputImage!,
              '$prefix/enhancement',
            );
      pages.add(
        SessionPage(
          pageId: page.pageId,
          originalImage: original,
          processedImage: processed,
          cropMetadata: page.cropMetadata,
          enhancementMetadata: SessionEnhancementMetadata(
            filter: page.enhancementMetadata.filter,
            parameters: page.enhancementMetadata.parameters,
            outputImage: output,
            processorVersion: page.enhancementMetadata.processorVersion,
          ),
          rotationMetadata: page.rotationMetadata,
        ),
      );
    }
    return ScanSession(
      sessionId: session.sessionId,
      createdAt: session.createdAt,
      pages: pages,
      currentPageId: session.currentPageId,
      scanMode: session.scanMode,
      coverPageId: session.coverPageId,
      pageLimit: session.pageLimit,
    );
  }

  @override
  Future<ScanSession?> read() async {
    final value = await _storage.readJson(_recordId);
    if (value == null) {
      return null;
    }
    final sessionId = value['sessionId'] as String;
    final pages = <SessionPage>[];
    for (final raw in value['pages']! as List<dynamic>) {
      final page = raw as Map<String, dynamic>;
      final enhancement = page['enhancement'] as Map<String, dynamic>;
      pages.add(
        SessionPage(
          pageId: page['pageId'] as String,
          originalImage: await _decodeImage(
            page['original'] as Map<String, dynamic>,
          ),
          processedImage: page['processed'] == null
              ? null
              : await _decodeImage(page['processed'] as Map<String, dynamic>),
          cropMetadata: _decodeCrop(page['crop'] as Map<String, dynamic>?),
          enhancementMetadata: SessionEnhancementMetadata(
            filter: SessionEnhancementFilter.values.byName(
              enhancement['filter'] as String,
            ),
            parameters: _decodeParameters(
              enhancement['parameters'] as Map<String, dynamic>,
            ),
            outputImage: enhancement['output'] == null
                ? null
                : await _decodeImage(
                    enhancement['output'] as Map<String, dynamic>,
                  ),
            processorVersion: enhancement['processorVersion'] as String,
          ),
          rotationMetadata: SessionRotationMetadata(
            quarterTurns: page['rotation'] as int,
          ),
        ),
      );
    }
    return ScanSession(
      sessionId: sessionId,
      createdAt: DateTime.parse(value['createdAt'] as String),
      pages: pages,
      currentPageId: value['currentPageId'] as String?,
      scanMode: ScanMode.values.byName(value['scanMode'] as String),
      coverPageId: value['coverPageId'] as String?,
      pageLimit: value['pageLimit'] as int? ?? ScanSession.maximumPages,
    );
  }

  @override
  Future<void> save(ScanSession session) async {
    await _storage.writeJson(_recordId, <String, Object?>{
      'schemaVersion': 1,
      'sessionId': session.sessionId,
      'createdAt': session.createdAt.toUtc().toIso8601String(),
      'currentPageId': session.currentPageId,
      'scanMode': session.scanMode.name,
      'coverPageId': session.coverPageId,
      'pageLimit': session.pageLimit,
      'pages': session.pages.map(_encodePage).toList(growable: false),
    });
  }

  @override
  Future<void> clear() => _storage.deleteRecord(_recordId);

  Map<String, Object?> _encodePage(SessionPage page) {
    return <String, Object?>{
      'pageId': page.pageId,
      'original': _encodeImage(page.originalImage),
      'processed': page.processedImage == null
          ? null
          : _encodeImage(page.processedImage!),
      'crop': _encodeCrop(page.cropMetadata),
      'enhancement': <String, Object?>{
        'filter': page.enhancementMetadata.filter.name,
        'parameters': _encodeParameters(page.enhancementMetadata.parameters),
        'output': page.enhancementMetadata.outputImage == null
            ? null
            : _encodeImage(page.enhancementMetadata.outputImage!),
        'processorVersion': page.enhancementMetadata.processorVersion,
      },
      'rotation': page.rotationMetadata.quarterTurns,
    };
  }

  Map<String, Object?> _encodeImage(SessionImageReference image) {
    final assetId = _storage.assetIdFor(image.uri);
    if (assetId == null) {
      throw StateError('A session image was not protected before persistence.');
    }
    return <String, Object?>{
      'assetId': assetId,
      'width': image.width,
      'height': image.height,
    };
  }

  Future<SessionImageReference> _decodeImage(Map<String, dynamic> value) async {
    final file = await _storage.materializeFile(value['assetId'] as String);
    return SessionImageReference(
      uri: file.uri,
      width: value['width'] as int,
      height: value['height'] as int,
    );
  }

  Map<String, Object?>? _encodeCrop(SessionCropMetadata? crop) {
    if (crop == null) {
      return null;
    }
    return <String, Object?>{
      'quarterTurns': crop.sourceQuarterTurns,
      'corners': crop.corners
          .map((point) => <String, double>{'x': point.x, 'y': point.y})
          .toList(growable: false),
    };
  }

  SessionCropMetadata? _decodeCrop(Map<String, dynamic>? value) {
    if (value == null) {
      return null;
    }
    return SessionCropMetadata(
      corners: (value['corners'] as List<dynamic>)
          .map((raw) {
            final point = raw as Map<String, dynamic>;
            return SessionCropPoint(
              x: (point['x'] as num).toDouble(),
              y: (point['y'] as num).toDouble(),
            );
          })
          .toList(growable: false),
      sourceQuarterTurns: value['quarterTurns'] as int,
    );
  }

  Map<String, Object?> _encodeParameters(SessionEnhancementParameters value) {
    return <String, Object?>{
      'adaptiveContrast': value.adaptiveContrast,
      'adaptiveBrightness': value.adaptiveBrightness,
      'shadowRemoval': value.shadowRemoval,
      'highlightRecovery': value.highlightRecovery,
      'noiseReduction': value.noiseReduction,
      'backgroundWhitening': value.backgroundWhitening,
      'sharpening': value.sharpening,
      'colorSaturation': value.colorSaturation,
      'deskewDegrees': value.deskewDegrees,
    };
  }

  SessionEnhancementParameters _decodeParameters(Map<String, dynamic> value) {
    double read(String key) => (value[key] as num).toDouble();
    return SessionEnhancementParameters(
      adaptiveContrast: read('adaptiveContrast'),
      adaptiveBrightness: read('adaptiveBrightness'),
      shadowRemoval: read('shadowRemoval'),
      highlightRecovery: read('highlightRecovery'),
      noiseReduction: read('noiseReduction'),
      backgroundWhitening: read('backgroundWhitening'),
      sharpening: read('sharpening'),
      colorSaturation: read('colorSaturation'),
      deskewDegrees: read('deskewDegrees'),
    );
  }
}
