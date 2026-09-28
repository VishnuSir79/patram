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
    await _share(title: document.title, documents: [document]);
  }

  @override
  Future<void> shareDocumentsImages(List<LibraryDocument> documents) async {
    if (documents.isEmpty) {
      return;
    }
    await _share(
      title: documents.length == 1
          ? documents.single.title
          : '${documents.length} Patram documents',
      documents: documents,
    );
  }

  Future<void> _share({
    required String title,
    required List<LibraryDocument> documents,
  }) async {
    await _channel.invokeMethod<void>('shareImages', <String, Object?>{
      'title': title,
      'pages': documents
          .expand((document) => document.pages)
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
