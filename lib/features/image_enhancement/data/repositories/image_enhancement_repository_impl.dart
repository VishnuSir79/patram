import 'dart:collection';

import 'package:patram/features/document_session/domain/entities/session_image.dart';
import 'package:patram/features/image_enhancement/data/datasources/image_enhancement_engine.dart';
import 'package:patram/features/image_enhancement/domain/entities/image_enhancement_result.dart';
import 'package:patram/features/image_enhancement/domain/repositories/image_enhancement_repository.dart';

/// Active-page-only repository with a bounded seven-filter preview cache.
final class ImageEnhancementRepositoryImpl
    implements ImageEnhancementRepository {
  /// Creates the repository.
  ImageEnhancementRepositoryImpl(this._engine);

  static const _maximumCachedPreviews = 7;
  final ImageEnhancementEngine _engine;
  final LinkedHashMap<_PreviewKey, Future<ImageEnhancementPreview>>
  _previewCache = LinkedHashMap();
  Uri? _activeSource;

  @override
  Future<ImageEnhancementPreview> renderPreview({
    required SessionImageReference source,
    required SessionEnhancementFilter filter,
    required SessionEnhancementParameters parameters,
    required int maximumDimension,
  }) {
    if (_activeSource != source.uri) {
      clearPreviewCache();
      _activeSource = source.uri;
    }
    final key = _PreviewKey(
      source: source,
      filter: filter,
      parameters: parameters,
      maximumDimension: maximumDimension,
    );
    final cached = _previewCache.remove(key);
    if (cached != null) {
      _previewCache[key] = cached;
      return cached;
    }
    final future = _engine
        .renderPreview(
          source: source,
          filter: filter,
          parameters: parameters,
          maximumDimension: maximumDimension,
        )
        .then(
          (preview) => preview,
          onError: (Object error, StackTrace stackTrace) {
            _previewCache.remove(key);
            Error.throwWithStackTrace(error, stackTrace);
          },
        );
    _previewCache[key] = future;
    if (_previewCache.length > _maximumCachedPreviews) {
      _previewCache.remove(_previewCache.keys.first);
    }
    return future;
  }

  @override
  Future<ImageEnhancementOutput> renderOutput({
    required SessionImageReference source,
    required SessionEnhancementFilter filter,
    required SessionEnhancementParameters parameters,
  }) {
    return _engine.renderOutput(
      source: source,
      filter: filter,
      parameters: parameters,
    );
  }

  @override
  Future<void> commitOutput(SessionImageReference output) {
    return _engine.commitOutput(output);
  }

  @override
  Future<void> discardOutput(SessionImageReference output) {
    return _engine.discardOutput(output);
  }

  @override
  void clearPreviewCache() {
    _previewCache.clear();
    _activeSource = null;
  }
}

final class _PreviewKey {
  const _PreviewKey({
    required this.source,
    required this.filter,
    required this.parameters,
    required this.maximumDimension,
  });

  final SessionImageReference source;
  final SessionEnhancementFilter filter;
  final SessionEnhancementParameters parameters;
  final int maximumDimension;

  @override
  bool operator ==(Object other) {
    return other is _PreviewKey &&
        other.source == source &&
        other.filter == filter &&
        other.parameters == parameters &&
        other.maximumDimension == maximumDimension;
  }

  @override
  int get hashCode => Object.hash(source, filter, parameters, maximumDimension);
}
