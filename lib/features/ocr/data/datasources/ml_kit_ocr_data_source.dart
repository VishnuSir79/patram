import 'package:flutter/services.dart';
import 'package:patram/features/ocr/data/datasources/ocr_data_source.dart';

/// Android platform boundary for bundled Google ML Kit text recognition.
final class MlKitOcrDataSource implements OcrDataSource {
  /// Creates the data source with an injectable channel for tests.
  MlKitOcrDataSource({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel(_channelName);

  static const _channelName = 'in.patram.app/ocr';
  final MethodChannel _channel;

  @override
  Future<void> cancel(String requestId) async {
    try {
      await _channel.invokeMethod<bool>('cancelOcr', {'requestId': requestId});
    } on PlatformException catch (error) {
      throw OcrDataException(error.code);
    }
  }

  @override
  Future<OcrOutputData> recognize({
    required String requestId,
    required String path,
    required int rotationDegrees,
  }) async {
    try {
      final value = await _channel.invokeMethod<Object?>('recognizePage', {
        'requestId': requestId,
        'path': path,
        'rotationDegrees': rotationDegrees,
      });
      return _parseOutput(value);
    } on PlatformException catch (error) {
      throw OcrDataException(error.code);
    } on FormatException {
      throw const OcrDataException('ocr_invalid_response');
    }
  }

  OcrOutputData _parseOutput(Object? value) {
    final map = _asMap(value);
    final lines = _asList(
      map['lines'],
    ).map((line) => _parseLine(_asMap(line))).toList(growable: false);
    return OcrOutputData(
      text: _asString(map['text']),
      script: _asString(map['script']),
      confidence: _asNullableDouble(map['confidence']),
      engineVersion: _asString(map['engineVersion']),
      languages: _asList(
        map['languages'],
      ).map(_asString).toList(growable: false),
      lines: lines,
    );
  }

  OcrLineData _parseLine(Map<Object?, Object?> map) {
    final bounds = map['bounds'];
    final boundsMap = bounds == null ? null : _asMap(bounds);
    return OcrLineData(
      text: _asString(map['text']),
      left: _boundValue(boundsMap, 'left'),
      top: _boundValue(boundsMap, 'top'),
      right: _boundValue(boundsMap, 'right'),
      bottom: _boundValue(boundsMap, 'bottom'),
      confidence: _asNullableDouble(map['confidence']),
      languageTag: _asNullableString(map['languageTag']),
    );
  }

  double? _boundValue(Map<Object?, Object?>? map, String key) {
    return map == null ? null : _asNullableDouble(map[key]);
  }

  Map<Object?, Object?> _asMap(Object? value) {
    if (value case final Map<Object?, Object?> map) {
      return map;
    }
    throw const FormatException('Expected a map.');
  }

  List<Object?> _asList(Object? value) {
    if (value case final List<Object?> list) {
      return list;
    }
    throw const FormatException('Expected a list.');
  }

  String _asString(Object? value) {
    if (value case final String text) {
      return text;
    }
    throw const FormatException('Expected a string.');
  }

  String? _asNullableString(Object? value) {
    return value == null ? null : _asString(value);
  }

  double? _asNullableDouble(Object? value) {
    if (value == null) {
      return null;
    }
    if (value case final num number) {
      return number.toDouble();
    }
    throw const FormatException('Expected a number.');
  }
}
