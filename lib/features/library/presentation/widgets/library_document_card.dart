import 'package:flutter/material.dart';
import 'package:patram/app/theme/radius.dart';
import 'package:patram/app/theme/spacing.dart';
import 'package:patram/core/localization/patram_localizations.dart';
import 'package:patram/features/document_session/domain/repositories/session_image_repository.dart';
import 'package:patram/features/document_session/presentation/widgets/session_image_view.dart';
import 'package:patram/features/library/domain/entities/library_document.dart';

enum LibraryDocumentAction { share, rename, duplicate, favorite, delete }

class LibraryDocumentCard extends StatelessWidget {
  const LibraryDocumentCard({
    required this.document,
    required this.isGrid,
    required this.selected,
    required this.onOpen,
    required this.onLongPress,
    required this.onAction,
    super.key,
  });

  final LibraryDocument document;
  final bool isGrid;
  final bool selected;
  final VoidCallback onOpen;
  final VoidCallback onLongPress;
  final ValueChanged<LibraryDocumentAction> onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pageLabel = context.patramText(
      english:
          '${document.pageCount} ${document.pageCount == 1 ? 'page' : 'pages'}',
      hindi: '${document.pageCount} पृष्ठ',
    );
    final date = MaterialLocalizations.of(
      context,
    ).formatShortDate(document.updatedAt);
    final thumbnail = ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.control),
      child: ColoredBox(
        color: theme.colorScheme.surfaceContainerLow,
        child: SessionImageView(
          image: document.coverPage.approvedImage,
          variant: SessionImageVariant.thumbnail,
          quarterTurns: document.coverPage.rotationQuarterTurns,
          semanticLabel: context.patramText(
            english: 'Preview of ${document.title}',
            hindi: '${document.title} का पूर्वावलोकन',
          ),
          fit: BoxFit.cover,
        ),
      ),
    );
    return Semantics(
      container: true,
      button: true,
      label: context.patramText(
        english: '${document.title}, $pageLabel, updated $date',
        hindi: '${document.title}, $pageLabel, $date को अपडेट किया गया',
      ),
      selected: selected,
      onTap: onOpen,
      child: Card(
        color: selected ? theme.colorScheme.secondaryContainer : null,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onOpen,
          onLongPress: onLongPress,
          child: isGrid
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: thumbnail),
                    _Details(
                      document: document,
                      metadata: '$pageLabel · $date',
                      onAction: onAction,
                    ),
                  ],
                )
              : Padding(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  child: Row(
                    children: [
                      SizedBox(
                        width: AppSpacing.hero,
                        height: AppSpacing.hero,
                        child: thumbnail,
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: _Details(
                          document: document,
                          metadata: '$pageLabel · $date',
                          onAction: onAction,
                        ),
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}

class _Details extends StatelessWidget {
  const _Details({
    required this.document,
    required this.metadata,
    required this.onAction,
  });

  final LibraryDocument document;
  final String metadata;
  final ValueChanged<LibraryDocumentAction> onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        document.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    if (document.isFavorite)
                      const Padding(
                        padding: EdgeInsets.only(left: AppSpacing.xxs),
                        child: Icon(Icons.star_rounded, size: AppSpacing.lg),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  metadata,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          PopupMenuButton<LibraryDocumentAction>(
            tooltip: context.patramText(
              english: 'Document actions',
              hindi: 'दस्तावेज़ विकल्प',
            ),
            onSelected: onAction,
            itemBuilder: (context) => [
              PopupMenuItem(
                value: LibraryDocumentAction.share,
                child: Text(
                  context.patramText(english: 'Share', hindi: 'साझा करें'),
                ),
              ),
              PopupMenuItem(
                value: LibraryDocumentAction.rename,
                child: Text(
                  context.patramText(english: 'Rename', hindi: 'नाम बदलें'),
                ),
              ),
              PopupMenuItem(
                value: LibraryDocumentAction.duplicate,
                child: Text(
                  context.patramText(
                    english: 'Duplicate',
                    hindi: 'प्रतिलिपि बनाएँ',
                  ),
                ),
              ),
              PopupMenuItem(
                value: LibraryDocumentAction.favorite,
                child: Text(
                  document.isFavorite
                      ? context.patramText(
                          english: 'Remove favorite',
                          hindi: 'पसंदीदा से हटाएँ',
                        )
                      : context.patramText(
                          english: 'Favorite',
                          hindi: 'पसंदीदा बनाएँ',
                        ),
                ),
              ),
              PopupMenuItem(
                value: LibraryDocumentAction.delete,
                child: Text(
                  context.patramText(english: 'Delete', hindi: 'हटाएँ'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
