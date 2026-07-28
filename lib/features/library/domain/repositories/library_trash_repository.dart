import 'package:patram/features/library/domain/entities/library_document.dart';

abstract interface class LibraryTrashRepository {
  Future<List<LibraryDocument>> readTrash();

  Future<LibraryDocument> restore(String documentId, DateTime restoredAt);

  Future<void> deletePermanently(String documentId);

  Future<void> eraseLibrary();
}
