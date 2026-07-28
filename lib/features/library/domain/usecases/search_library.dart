import 'package:patram/features/library/domain/entities/library_document.dart';

final class SearchLibrary {
  const SearchLibrary();

  List<LibraryDocument> call({
    required List<LibraryDocument> documents,
    required String query,
    required LibraryFilter filter,
    required LibrarySort sort,
    required DateTime now,
  }) {
    final needle = query.trim().toLowerCase();
    final recentCutoff = now.subtract(const Duration(days: 30));
    final filtered = documents
        .where((document) {
          final inFilter = switch (filter) {
            LibraryFilter.all => true,
            LibraryFilter.favorites => document.isFavorite,
            LibraryFilter.recent =>
              (document.lastOpenedAt ?? document.updatedAt).isAfter(
                recentCutoff,
              ),
          };
          if (!inFilter || needle.isEmpty) {
            return inFilter;
          }
          return document.title.toLowerCase().contains(needle) ||
              document.searchableText.toLowerCase().contains(needle) ||
              document.tags.any((tag) => tag.toLowerCase().contains(needle));
        })
        .toList(growable: false);
    final sorted = [...filtered]
      ..sort((left, right) {
        return switch (sort) {
          LibrarySort.recentlyUpdated => right.updatedAt.compareTo(
            left.updatedAt,
          ),
          LibrarySort.title => left.title.toLowerCase().compareTo(
            right.title.toLowerCase(),
          ),
          LibrarySort.dateCreated => right.createdAt.compareTo(left.createdAt),
        };
      });
    return List.unmodifiable(sorted);
  }
}
