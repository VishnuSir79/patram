import 'package:patram/core/security/secure_storage.dart';
import 'package:patram/features/document_session/data/repositories/encrypted_scan_session_recovery_repository.dart';
import 'package:patram/features/document_session/domain/entities/scan_session.dart';
import 'package:patram/features/document_session/domain/entities/session_image.dart';
import 'package:patram/features/document_session/domain/entities/session_page.dart';
import 'package:patram/features/smart_id/domain/entities/smart_id_document.dart';
import 'package:patram/features/smart_id/domain/repositories/smart_id_recovery_repository.dart';

final class EncryptedSmartIdRecoveryRepository
    implements SmartIdRecoveryRepository {
  const EncryptedSmartIdRecoveryRepository(this._storage);

  static const _recordId = 'recovery/smart_id_v1';

  final SecureStorage _storage;

  @override
  Future<void> clear() => _storage.deleteRecord(_recordId);

  @override
  Future<SmartIdSession> secureImages(SmartIdSession session) async {
    final captures = session.orderedCaptures;
    if (captures.isEmpty) {
      return session;
    }
    final temporary = ScanSession(
      sessionId: session.sessionId,
      createdAt: session.createdAt,
      pages: captures.map((capture) => capture.page).toList(growable: false),
      currentPageId: captures.first.page.pageId,
      scanMode: ScanMode.idCard,
      coverPageId: captures.first.page.pageId,
    );
    final secured = await EncryptedScanSessionRecoveryRepository(
      _storage,
    ).secureImages(temporary);
    SmartIdSideCapture? front;
    SmartIdSideCapture? back;
    for (final entry in captures.indexed) {
      final capture = entry.$2.copyWith(page: secured.pages[entry.$1]);
      if (capture.side == SmartIdSide.front) {
        front = capture;
      } else {
        back = capture;
      }
    }
    return SmartIdSession(
      sessionId: session.sessionId,
      createdAt: session.createdAt,
      specification: session.specification,
      orientation: session.orientation,
      marginMillimeters: session.marginMillimeters,
      front: front,
      back: back,
    );
  }

  @override
  Future<SmartIdSession?> read() async {
    final value = await _storage.readJson(_recordId);
    if (value == null) {
      return null;
    }
    return SmartIdSession(
      sessionId: value['sessionId'] as String,
      createdAt: DateTime.parse(value['createdAt'] as String),
      specification: SmartIdSpecification.forType(
        SmartIdType.values.byName(value['type'] as String),
      ),
      orientation: SmartIdOrientation.values.byName(
        value['orientation'] as String,
      ),
      marginMillimeters: (value['marginMillimeters'] as num).toDouble(),
      front: await _decodeCapture(
        SmartIdSide.front,
        value['front'] as Map<String, dynamic>?,
      ),
      back: await _decodeCapture(
        SmartIdSide.back,
        value['back'] as Map<String, dynamic>?,
      ),
    );
  }

  @override
  Future<void> save(SmartIdSession session) async {
    await _storage.writeJson(_recordId, <String, Object?>{
      'schemaVersion': 1,
      'sessionId': session.sessionId,
      'createdAt': session.createdAt.toIso8601String(),
      'type': session.specification.type.name,
      'orientation': session.orientation.name,
      'marginMillimeters': session.marginMillimeters,
      'front': _encodeCapture(session.front),
      'back': _encodeCapture(session.back),
    });
  }

  Map<String, Object?>? _encodeCapture(SmartIdSideCapture? capture) {
    if (capture == null) {
      return null;
    }
    final page = capture.page;
    return <String, Object?>{
      'pageId': page.pageId,
      'original': _encodeImage(page.originalImage),
      'processed': page.processedImage == null
          ? null
          : _encodeImage(page.processedImage!),
      'crop': page.cropMetadata == null
          ? null
          : <String, Object?>{
              'quarterTurns': page.cropMetadata!.sourceQuarterTurns,
              'corners': page.cropMetadata!.corners
                  .map((point) => <String, double>{'x': point.x, 'y': point.y})
                  .toList(growable: false),
            },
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

  Future<SmartIdSideCapture?> _decodeCapture(
    SmartIdSide side,
    Map<String, dynamic>? value,
  ) async {
    if (value == null) {
      return null;
    }
    final crop = value['crop'] as Map<String, dynamic>?;
    final enhancement = value['enhancement'] as Map<String, dynamic>;
    return SmartIdSideCapture(
      side: side,
      page: SessionPage(
        pageId: value['pageId'] as String,
        originalImage: await _decodeImage(
          value['original'] as Map<String, dynamic>,
        ),
        processedImage: value['processed'] == null
            ? null
            : await _decodeImage(value['processed'] as Map<String, dynamic>),
        cropMetadata: crop == null
            ? null
            : SessionCropMetadata(
                corners: (crop['corners'] as List<dynamic>)
                    .map((raw) {
                      final point = raw as Map<String, dynamic>;
                      return SessionCropPoint(
                        x: (point['x'] as num).toDouble(),
                        y: (point['y'] as num).toDouble(),
                      );
                    })
                    .toList(growable: false),
                sourceQuarterTurns: crop['quarterTurns'] as int,
              ),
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
          quarterTurns: value['rotation'] as int,
        ),
      ),
    );
  }

  Map<String, Object?> _encodeImage(SessionImageReference image) {
    final assetId = _storage.assetIdFor(image.uri);
    if (assetId == null) {
      throw StateError('Smart ID image is not protected.');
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
