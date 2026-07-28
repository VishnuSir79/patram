import 'package:patram/features/document_session/domain/entities/session_image.dart';

enum LibrarySort { recentlyUpdated, title, dateCreated }

enum LibraryFilter { all, favorites, recent }

enum LibraryView { grid, list }

final class LibraryDocumentPage {
  const LibraryDocumentPage({
    required this.pageId,
    required this.pageIndex,
    required this.originalImage,
    required this.approvedImage,
    required this.rotationQuarterTurns,
    required this.ocrText,
  });

  final String pageId;
  final int pageIndex;
  final SessionImageReference originalImage;
  final SessionImageReference approvedImage;
  final int rotationQuarterTurns;
  final String ocrText;
}

final class LibraryDocument {
  LibraryDocument({
    required this.documentId,
    required this.title,
    required this.createdAt,
    required this.updatedAt,
    required this.lastOpenedAt,
    required this.isFavorite,
    this.trashedAt,
    required List<String> tags,
    required List<LibraryDocumentPage> pages,
  }) : assert(title.trim().isNotEmpty),
       assert(pages.isNotEmpty),
       tags = List.unmodifiable(tags),
       pages = List.unmodifiable(pages);

  final String documentId;
  final String title;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? lastOpenedAt;
  final bool isFavorite;
  final DateTime? trashedAt;
  final List<String> tags;
  final List<LibraryDocumentPage> pages;

  int get pageCount => pages.length;
  bool get isTrashed => trashedAt != null;
  LibraryDocumentPage get coverPage => pages.first;
  String get searchableText => pages.map((page) => page.ocrText).join('\n');

  LibraryDocument copyWith({
    String? title,
    DateTime? updatedAt,
    DateTime? lastOpenedAt,
    bool? isFavorite,
    DateTime? trashedAt,
    bool clearTrashedAt = false,
  }) {
    return LibraryDocument(
      documentId: documentId,
      title: title ?? this.title,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      lastOpenedAt: lastOpenedAt ?? this.lastOpenedAt,
      isFavorite: isFavorite ?? this.isFavorite,
      trashedAt: clearTrashedAt ? null : trashedAt ?? this.trashedAt,
      tags: tags,
      pages: pages,
    );
  }
}

final class LibraryPageInput {
  const LibraryPageInput({
    required this.pageId,
    required this.originalImage,
    required this.approvedImage,
    required this.rotationQuarterTurns,
    required this.ocrText,
  });

  final String pageId;
  final SessionImageReference originalImage;
  final SessionImageReference approvedImage;
  final int rotationQuarterTurns;
  final String ocrText;
}

final class LibraryDocumentDraft {
  LibraryDocumentDraft({
    required this.documentId,
    required this.title,
    required this.createdAt,
    required List<String> tags,
    required List<LibraryPageInput> pages,
  }) : tags = List.unmodifiable(tags),
       pages = List.unmodifiable(pages);

  final String documentId;
  final String title;
  final DateTime createdAt;
  final List<String> tags;
  final List<LibraryPageInput> pages;
}
