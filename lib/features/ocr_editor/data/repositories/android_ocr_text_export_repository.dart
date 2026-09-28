import 'package:flutter/services.dart';
import 'package:patram/features/ocr_editor/domain/repositories/ocr_text_export_repository.dart';

final class AndroidOcrTextExportRepository implements OcrTextExportRepository {
  const AndroidOcrTextExportRepository([
    this._channel = const MethodChannel('in.patram.app/image_export'),
  ]);

  final MethodChannel _channel;

  @override
  Future<void> shareText({required String title, required String text}) {
    return _channel.invokeMethod<void>('shareText', <String, Object?>{
      'title': title,
      'text': text,
    });
  }
}
