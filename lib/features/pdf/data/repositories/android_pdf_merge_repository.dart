import 'dart:io';

import 'package:flutter/services.dart';
import 'package:patram/features/pdf/domain/repositories/pdf_merge_repository.dart';

final class AndroidPdfMergeRepository implements PdfMergeRepository {
  const AndroidPdfMergeRepository([
    this._channel = const MethodChannel('in.patram.app/pdf_merge'),
  ]);

  final MethodChannel _channel;

  @override
  Future<List<Uri>> selectSources() async {
    if (!Platform.isAndroid) {
      throw UnsupportedError('PDF merge requires Android.');
    }
    final paths =
        await _channel.invokeListMethod<String>('selectPdfs') ?? const [];
    return paths.map(Uri.file).toList(growable: false);
  }

  @override
  Future<Uri> merge(List<Uri> sources) async {
    final path = await _channel.invokeMethod<String>(
      'mergePdfs',
      <String, Object?>{
        'paths': sources.map((source) => source.toFilePath()).toList(),
      },
    );
    if (path == null || path.isEmpty) {
      throw StateError('The merged PDF was not produced.');
    }
    return Uri.file(path);
  }

  @override
  Future<void> share(Uri output) {
    return _channel.invokeMethod<void>('sharePdf', <String, Object?>{
      'path': output.toFilePath(),
    });
  }

  @override
  Future<void> clearTemporaryFiles() {
    return _channel.invokeMethod<void>('clearTemporaryFiles');
  }
}
