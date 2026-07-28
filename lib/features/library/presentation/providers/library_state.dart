import 'package:patram/features/library/domain/entities/library_document.dart';

enum LibraryStatus { loading, ready, failure }

final class LibraryState {
  const LibraryState({
    required this.status,
    required this.documents,
    required this.visibleDocuments,
    required this.query,
    required this.filter,
    required this.sort,
    required this.view,
    required this.isMutating,
    required this.failureMessage,
    required this.revision,
  });

  const LibraryState.initial()
    : status = LibraryStatus.loading,
      documents = const [],
      visibleDocuments = const [],
      query = '',
      filter = LibraryFilter.all,
      sort = LibrarySort.recentlyUpdated,
      view = LibraryView.list,
      isMutating = false,
      failureMessage = null,
      revision = 0;

  final LibraryStatus status;
  final List<LibraryDocument> documents;
  final List<LibraryDocument> visibleDocuments;
  final String query;
  final LibraryFilter filter;
  final LibrarySort sort;
  final LibraryView view;
  final bool isMutating;
  final String? failureMessage;
  final int revision;

  LibraryState copyWith({
    LibraryStatus? status,
    List<LibraryDocument>? documents,
    List<LibraryDocument>? visibleDocuments,
    String? query,
    LibraryFilter? filter,
    LibrarySort? sort,
    LibraryView? view,
    bool? isMutating,
    String? failureMessage,
    bool clearFailure = false,
    int? revision,
  }) {
    return LibraryState(
      status: status ?? this.status,
      documents: documents ?? this.documents,
      visibleDocuments: visibleDocuments ?? this.visibleDocuments,
      query: query ?? this.query,
      filter: filter ?? this.filter,
      sort: sort ?? this.sort,
      view: view ?? this.view,
      isMutating: isMutating ?? this.isMutating,
      failureMessage: clearFailure
          ? null
          : failureMessage ?? this.failureMessage,
      revision: revision ?? this.revision,
    );
  }
}
