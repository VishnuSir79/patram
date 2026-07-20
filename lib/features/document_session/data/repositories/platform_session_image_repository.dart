import 'dart:async';
import 'dart:collection';

import 'package:flutter/services.dart';
import 'package:patram/features/document_session/domain/entities/document_session_failure.dart';
import 'package:patram/features/document_session/domain/entities/session_image.dart';
import 'package:patram/features/document_session/domain/repositories/session_image_repository.dart';

/// Native, bounded image renderer with small encoded-byte LRU caches.
final class PlatformSessionImageRepository implements SessionImageRepository {
  /// Creates the repository.
  PlatformSessionImageRepository();

  static const _channel = MethodChannel('in.patram.app/document_vision');
  static const _thumbnailMaximumDimension = 256;
  static const _previewMaximumDimension = 1600;
  static const _thumbnailCacheLimit = 40;
  static const _previewCacheLimit = 3;

  final LinkedHashMap<String, Future<Uint8List>> _thumbnailCache =
      LinkedHashMap();
  final LinkedHashMap<String, Future<Uint8List>> _previewCache =
      LinkedHashMap();

  @override
  Future<Uint8List> load(
    SessionImageReference image,
    SessionImageVariant variant,
  ) {
    if (image.uri.scheme != 'file') {
      return Future.error(
        const DocumentSessionFailure(
          kind: DocumentSessionFailureKind.imageUnavailable,
          code: 'document_session_image_not_local',
        ),
      );
    }
    final maximumDimension = variant == SessionImageVariant.thumbnail
        ? _thumbnailMaximumDimension
        : _previewMaximumDimension;
    final cache = variant == SessionImageVariant.thumbnail
        ? _thumbnailCache
        : _previewCache;
    final limit = variant == SessionImageVariant.thumbnail
        ? _thumbnailCacheLimit
        : _previewCacheLimit;
    final key = '${image.uri}|$maximumDimension';
    final cached = cache.remove(key);
    if (cached != null) {
      cache[key] = cached;
      return cached;
    }
    final pending = _render(image, maximumDimension);
    cache[key] = pending;
    while (cache.length > limit) {
      cache.remove(cache.keys.first);
    }
    unawaited(
      pending.then<void>(
        (_) {},
        onError: (error, stackTrace) {
          cache.remove(key);
        },
      ),
    );
    return pending;
  }

  @override
  void clearCache() {
    _thumbnailCache.clear();
    _previewCache.clear();
  }

  Future<Uint8List> _render(
    SessionImageReference image,
    int maximumDimension,
  ) async {
    try {
      final bytes = await _channel.invokeMethod<Uint8List>(
        'renderPreview',
        <String, Object?>{
          'path': image.uri.toFilePath(),
          'maximumDimension': maximumDimension,
        },
      );
      if (bytes == null || bytes.isEmpty) {
        throw const FormatException('Image renderer returned no data.');
      }
      return bytes;
    } on Object {
      throw const DocumentSessionFailure(
        kind: DocumentSessionFailureKind.imageUnavailable,
        code: 'document_session_image_unavailable',
      );
    }
  }
}
