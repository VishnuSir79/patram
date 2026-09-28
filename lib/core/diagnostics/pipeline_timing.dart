import 'dart:developer' as developer;

/// Emits content-free timing checkpoints for local pipeline diagnosis.
abstract final class PipelineTiming {
  static const _loggerName = 'PatramPipeline';

  /// Measures one asynchronous pipeline stage and preserves its result/error.
  static Future<T> measure<T>(
    String stage,
    Future<T> Function() operation, {
    int? pageCount,
    int? pageIndex,
  }) async {
    final stopwatch = Stopwatch()..start();
    _emit(
      stage: stage,
      outcome: 'started',
      elapsedMilliseconds: 0,
      pageCount: pageCount,
      pageIndex: pageIndex,
    );
    try {
      final result = await operation();
      stopwatch.stop();
      _emit(
        stage: stage,
        outcome: 'completed',
        elapsedMilliseconds: stopwatch.elapsedMilliseconds,
        pageCount: pageCount,
        pageIndex: pageIndex,
      );
      return result;
    } on Object {
      stopwatch.stop();
      _emit(
        stage: stage,
        outcome: 'failed',
        elapsedMilliseconds: stopwatch.elapsedMilliseconds,
        pageCount: pageCount,
        pageIndex: pageIndex,
      );
      rethrow;
    }
  }

  /// Measures one synchronous pipeline stage and preserves its result/error.
  static T measureSync<T>(
    String stage,
    T Function() operation, {
    int? pageCount,
    int? pageIndex,
  }) {
    final stopwatch = Stopwatch()..start();
    _emit(
      stage: stage,
      outcome: 'started',
      elapsedMilliseconds: 0,
      pageCount: pageCount,
      pageIndex: pageIndex,
    );
    try {
      final result = operation();
      stopwatch.stop();
      _emit(
        stage: stage,
        outcome: 'completed',
        elapsedMilliseconds: stopwatch.elapsedMilliseconds,
        pageCount: pageCount,
        pageIndex: pageIndex,
      );
      return result;
    } on Object {
      stopwatch.stop();
      _emit(
        stage: stage,
        outcome: 'failed',
        elapsedMilliseconds: stopwatch.elapsedMilliseconds,
        pageCount: pageCount,
        pageIndex: pageIndex,
      );
      rethrow;
    }
  }

  static void _emit({
    required String stage,
    required String outcome,
    required int elapsedMilliseconds,
    required int? pageCount,
    required int? pageIndex,
  }) {
    final fields = <String>[
      'stage=$stage',
      'outcome=$outcome',
      'elapsed_ms=$elapsedMilliseconds',
      if (pageCount != null) 'page_count=$pageCount',
      if (pageIndex != null) 'page_index=$pageIndex',
    ];
    developer.log(fields.join(' '), name: _loggerName);
  }
}
