import 'package:flutter/services.dart';
import 'package:patram/features/library/domain/entities/library_document.dart';
import 'package:patram/features/library/domain/repositories/image_export_repository.dart';

final class AndroidImageExportRepository implements ImageExportRepository {
  const AndroidImageExportRepository([
    this._channel = const MethodChannel('in.patram.app/image_export'),
  ]);

  final MethodChannel _channel;

  @override
  Future<void> shareDocumentImages(LibraryDocument document) async {
    await _channel.invokeMethod<void>('shareImages', <String, Object?>{
      'title': document.title,
      'pages': document.pages
          .map(
            (page) => <String, Object?>{
              'path': page.approvedImage.uri.toFilePath(),
              'quarterTurns': page.rotationQuarterTurns,
            },
          )
          .toList(growable: false),
    });
  }
}
