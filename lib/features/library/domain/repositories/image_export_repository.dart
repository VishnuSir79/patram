import 'package:patram/features/library/domain/entities/library_document.dart';

/// User-initiated Android handoff for approved document images.
abstract interface class ImageExportRepository {
  Future<void> shareDocumentImages(LibraryDocument document);

  Future<void> shareDocumentsImages(List<LibraryDocument> documents);
}
