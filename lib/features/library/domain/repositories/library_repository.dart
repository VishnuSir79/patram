import 'package:patram/features/library/domain/entities/library_document.dart';

abstract interface class LibraryRepository {
  Future<List<LibraryDocument>> readAll();

  Future<LibraryDocument> create(LibraryDocumentDraft draft);

  Future<LibraryDocument> save(LibraryDocumentDraft draft);

  Future<LibraryDocument> rename(
    String documentId,
    String title,
    DateTime changedAt,
  );

  Future<LibraryDocument> setFavorite(
    String documentId,
    bool isFavorite,
    DateTime changedAt,
  );

  Future<LibraryDocument> markOpened(String documentId, DateTime openedAt);

  Future<LibraryDocument> duplicate(
    String documentId,
    String duplicateId,
    DateTime createdAt,
  );

  Future<void> delete(String documentId);
}
