import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:patram/app/theme/spacing.dart';
import 'package:patram/core/localization/patram_localizations.dart';
import 'package:patram/core/widgets/app_search_bar.dart';
import 'package:patram/core/widgets/empty_state.dart';
import 'package:patram/core/widgets/error_view.dart';
import 'package:patram/core/widgets/loading_view.dart';
import 'package:patram/core/widgets/patram_app_bar.dart';
import 'package:patram/core/widgets/patram_scaffold.dart';
import 'package:patram/core/widgets/secondary_button.dart';
import 'package:patram/features/library/domain/entities/library_document.dart';
import 'package:patram/features/library/presentation/providers/library_provider.dart';
import 'package:patram/features/library/presentation/providers/library_state.dart';
import 'package:patram/features/library/presentation/widgets/library_document_card.dart';

class LibraryPage extends ConsumerStatefulWidget {
  const LibraryPage({
    required this.onScanDocument,
    required this.onSmartId,
    required this.onOpenDocument,
    required this.onTrash,
    this.onSettings,
    super.key,
  });

  final VoidCallback onScanDocument;
  final VoidCallback onSmartId;
  final ValueChanged<LibraryDocument> onOpenDocument;
  final VoidCallback onTrash;
  final VoidCallback? onSettings;

  @override
  ConsumerState<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends ConsumerState<LibraryPage> {
  final _searchFocusNode = FocusNode();
  final _searchController = TextEditingController();
  final Set<String> _selectedDocumentIds = {};

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(libraryControllerProvider);
    final controller = ref.read(libraryControllerProvider.notifier);
    final selectionActive = _selectedDocumentIds.isNotEmpty;
    final scaffold = PatramScaffold(
      maxBodyWidth: AppSpacing.maxWideContentWidth,
      appBar: PatramAppBar(
        title: selectionActive
            ? context.patramText(
                english: '${_selectedDocumentIds.length} selected',
                hindi: '${_selectedDocumentIds.length} चुने गए',
              )
            : context.patramText(english: 'Patram', hindi: 'पत्रम्'),
        leading: selectionActive
            ? IconButton(
                tooltip: context.patramText(
                  english: 'Clear selection',
                  hindi: 'चयन हटाएँ',
                ),
                onPressed: _clearSelection,
                icon: const Icon(Icons.close_rounded),
              )
            : null,
        actions: selectionActive
            ? [
                IconButton(
                  tooltip: context.patramText(
                    english: 'Select all visible documents',
                    hindi: 'दिख रहे सभी दस्तावेज़ चुनें',
                  ),
                  onPressed: () => _selectAll(state.visibleDocuments),
                  icon: const Icon(Icons.select_all_rounded),
                ),
              ]
            : [
                IconButton(
                  tooltip: context.patramText(english: 'Trash', hindi: 'ट्रैश'),
                  onPressed: widget.onTrash,
                  icon: const Icon(Icons.delete_outline_rounded),
                ),
                IconButton(
                  tooltip: context.patramText(
                    english: 'Search documents',
                    hindi: 'दस्तावेज़ खोजें',
                  ),
                  onPressed: _searchFocusNode.requestFocus,
                  icon: const Icon(Icons.search_rounded),
                ),
                IconButton(
                  tooltip: context.patramText(
                    english: 'Settings',
                    hindi: 'सेटिंग्स',
                  ),
                  onPressed: widget.onSettings,
                  icon: const Icon(Icons.settings_outlined),
                ),
              ],
      ),
      contentPadding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.xs,
        AppSpacing.lg,
        AppSpacing.hero,
      ),
      floatingActionButton: selectionActive
          ? null
          : FloatingActionButton.extended(
              onPressed: widget.onScanDocument,
              icon: const Icon(Icons.document_scanner_outlined),
              label: Text(
                context.patramText(
                  english: 'Scan Document',
                  hindi: 'दस्तावेज़ स्कैन करें',
                ),
              ),
            ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppSearchBar(
            hintText: context.patramText(
              english: 'Search your documents',
              hindi: 'अपने दस्तावेज़ खोजें',
            ),
            semanticLabel: context.patramText(
              english: 'Search documents',
              hindi: 'दस्तावेज़ खोजें',
            ),
            controller: _searchController,
            focusNode: _searchFocusNode,
            onChanged: controller.setQuery,
          ),
          const SizedBox(height: AppSpacing.sm),
          if (selectionActive)
            _SelectionActions(
              onShare: () => unawaited(_shareSelected(state)),
              onFavorite: () => unawaited(_favoriteSelected(state, controller)),
              onDelete: () => unawaited(_deleteSelected(state, controller)),
            )
          else
            _LibraryControls(state: state, controller: controller),
          if (state.isMutating) const LinearProgressIndicator(),
          if (state.failureMessage case final message?)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: Text(
                message,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          const SizedBox(height: AppSpacing.xs),
          Expanded(child: _body(state, controller)),
        ],
      ),
    );
    return PopScope<Object?>(
      canPop: !selectionActive,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && selectionActive) {
          _clearSelection();
        }
      },
      child: scaffold,
    );
  }

  Widget _body(LibraryState state, LibraryController controller) {
    return switch (state.status) {
      LibraryStatus.loading => LoadingView(
        showSkeleton: true,
        message: context.patramText(
          english: 'Opening your library…',
          hindi: 'आपकी लाइब्रेरी खोली जा रही है…',
        ),
      ),
      LibraryStatus.failure => ErrorView(
        title: context.patramText(
          english: 'Library unavailable',
          hindi: 'लाइब्रेरी उपलब्ध नहीं है',
        ),
        message:
            state.failureMessage ?? 'Your local documents could not be read.',
        retryLabel: context.patramText(
          english: 'Try Again',
          hindi: 'फिर प्रयास करें',
        ),
        onRetry: () => unawaited(controller.refresh()),
      ),
      LibraryStatus.ready when state.documents.isEmpty => EmptyState(
        icon: Icons.description_outlined,
        title: context.patramText(
          english: 'No documents yet',
          hindi: 'अभी कोई दस्तावेज़ नहीं है',
        ),
        message: context.patramText(
          english:
              'Scan a document to make it searchable and keep it on this device.',
          hindi:
              'दस्तावेज़ को खोजने योग्य बनाने और इसी डिवाइस पर रखने के लिए स्कैन करें।',
        ),
        action: SecondaryButton(
          label: context.patramText(
            english: 'Smart ID Mode',
            hindi: 'स्मार्ट आईडी मोड',
          ),
          icon: Icons.badge_outlined,
          expand: false,
          onPressed: widget.onSmartId,
        ),
      ),
      LibraryStatus.ready when state.visibleDocuments.isEmpty => EmptyState(
        icon: Icons.search_off_rounded,
        title: context.patramText(
          english: 'No matching documents',
          hindi: 'कोई मेल खाता दस्तावेज़ नहीं मिला',
        ),
        message: context.patramText(
          english: 'Try a different search or library filter.',
          hindi: 'कोई दूसरी खोज या लाइब्रेरी फ़िल्टर आज़माएँ।',
        ),
      ),
      LibraryStatus.ready => RefreshIndicator(
        onRefresh: controller.refresh,
        child: state.view == LibraryView.grid
            ? GridView.builder(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.only(bottom: AppSpacing.hero),
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 260,
                  mainAxisSpacing: AppSpacing.sm,
                  crossAxisSpacing: AppSpacing.sm,
                  childAspectRatio: 0.78,
                ),
                itemCount: state.visibleDocuments.length,
                itemBuilder: (context, index) => _card(
                  state.visibleDocuments[index],
                  isGrid: true,
                  controller: controller,
                ),
              )
            : ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.only(bottom: AppSpacing.hero),
                itemCount: state.visibleDocuments.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: AppSpacing.xs),
                itemBuilder: (context, index) => _card(
                  state.visibleDocuments[index],
                  isGrid: false,
                  controller: controller,
                ),
              ),
      ),
    };
  }

  Widget _card(
    LibraryDocument document, {
    required bool isGrid,
    required LibraryController controller,
  }) {
    return RepaintBoundary(
      key: ValueKey(document.documentId),
      child: LibraryDocumentCard(
        document: document,
        isGrid: isGrid,
        selected: _selectedDocumentIds.contains(document.documentId),
        onOpen: () => _selectedDocumentIds.isEmpty
            ? _openDocument(document, controller)
            : _toggleSelection(document.documentId),
        onLongPress: () => _toggleSelection(document.documentId),
        onAction: (action) => _handleAction(action, document, controller),
      ),
    );
  }

  Future<void> _openDocument(
    LibraryDocument document,
    LibraryController controller,
  ) async {
    await controller.markOpened(document.documentId);
    if (!mounted) {
      return;
    }
    widget.onOpenDocument(document);
  }

  Future<void> _handleAction(
    LibraryDocumentAction action,
    LibraryDocument document,
    LibraryController controller,
  ) async {
    try {
      switch (action) {
        case LibraryDocumentAction.share:
          await ref
              .read(imageExportRepositoryProvider)
              .shareDocumentImages(document);
        case LibraryDocumentAction.rename:
          final title = await _requestTitle(document.title);
          if (title != null) {
            await controller.rename(document.documentId, title);
          }
        case LibraryDocumentAction.duplicate:
          await controller.duplicate(document.documentId);
        case LibraryDocumentAction.favorite:
          await controller.toggleFavorite(document);
        case LibraryDocumentAction.delete:
          if (await _confirmDelete(document.title)) {
            await controller.delete(document.documentId);
          }
      }
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.patramText(
                english: 'The document could not be changed.',
                hindi: 'दस्तावेज़ बदला नहीं जा सका।',
              ),
            ),
          ),
        );
      }
    }
  }

  void _toggleSelection(String documentId) {
    setState(() {
      if (!_selectedDocumentIds.add(documentId)) {
        _selectedDocumentIds.remove(documentId);
      }
    });
  }

  void _clearSelection() {
    setState(_selectedDocumentIds.clear);
  }

  void _selectAll(List<LibraryDocument> documents) {
    setState(() {
      _selectedDocumentIds.addAll(
        documents.map((document) => document.documentId),
      );
    });
  }

  List<LibraryDocument> _selectedDocuments(LibraryState state) {
    return state.documents
        .where((document) => _selectedDocumentIds.contains(document.documentId))
        .toList(growable: false);
  }

  Future<void> _shareSelected(LibraryState state) async {
    final documents = _selectedDocuments(state);
    if (documents.isEmpty) {
      return;
    }
    try {
      await ref
          .read(imageExportRepositoryProvider)
          .shareDocumentsImages(documents);
      if (mounted) {
        _clearSelection();
      }
    } on Object {
      _showMutationFailure(
        english: 'The selected documents could not be shared.',
        hindi: 'चुने गए दस्तावेज़ साझा नहीं किए जा सके।',
      );
    }
  }

  Future<void> _favoriteSelected(
    LibraryState state,
    LibraryController controller,
  ) async {
    final documents = _selectedDocuments(state);
    try {
      for (final document in documents.where(
        (document) => !document.isFavorite,
      )) {
        await controller.toggleFavorite(document);
      }
      if (mounted) {
        _clearSelection();
      }
    } on Object {
      _showMutationFailure(
        english: 'Favorites could not be updated.',
        hindi: 'पसंदीदा दस्तावेज़ अपडेट नहीं किए जा सके।',
      );
    }
  }

  Future<void> _deleteSelected(
    LibraryState state,
    LibraryController controller,
  ) async {
    final documents = _selectedDocuments(state);
    if (documents.isEmpty || !await _confirmBulkDelete(documents.length)) {
      return;
    }
    try {
      for (final document in documents) {
        await controller.delete(document.documentId);
      }
      if (mounted) {
        _clearSelection();
      }
    } on Object {
      _showMutationFailure(
        english: 'The selected documents could not be deleted.',
        hindi: 'चुने गए दस्तावेज़ हटाए नहीं जा सके।',
      );
    }
  }

  void _showMutationFailure({required String english, required String hindi}) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(context.patramText(english: english, hindi: hindi)),
      ),
    );
  }

  Future<String?> _requestTitle(String initial) async {
    final text = TextEditingController(text: initial);
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          context.patramText(
            english: 'Rename document',
            hindi: 'दस्तावेज़ का नाम बदलें',
          ),
        ),
        content: TextField(
          controller: text,
          autofocus: true,
          maxLength: 100,
          textInputAction: TextInputAction.done,
          decoration: InputDecoration(
            labelText: context.patramText(
              english: 'Document title',
              hindi: 'दस्तावेज़ शीर्षक',
            ),
          ),
          onSubmitted: (value) {
            if (value.trim().isNotEmpty) {
              Navigator.of(context).pop(value.trim());
            }
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(
              context.patramText(english: 'Cancel', hindi: 'रद्द करें'),
            ),
          ),
          FilledButton(
            onPressed: () {
              if (text.text.trim().isNotEmpty) {
                Navigator.of(context).pop(text.text.trim());
              }
            },
            child: Text(
              context.patramText(english: 'Rename', hindi: 'नाम बदलें'),
            ),
          ),
        ],
      ),
    );
    text.dispose();
    return result;
  }

  Future<bool> _confirmDelete(String title) async {
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(
              context.patramText(
                english: 'Delete document?',
                hindi: 'दस्तावेज़ हटाएँ?',
              ),
            ),
            content: Text(
              context.patramText(
                english:
                    '“$title” will move to Trash and can be restored for 30 days.',
                hindi:
                    '“$title” ट्रैश में जाएगा और 30 दिनों तक वापस लाया जा सकता है।',
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: Text(
                  context.patramText(english: 'Cancel', hindi: 'रद्द करें'),
                ),
              ),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: Text(
                  context.patramText(english: 'Delete', hindi: 'हटाएँ'),
                ),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<bool> _confirmBulkDelete(int count) async {
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(
              context.patramText(
                english: 'Delete $count documents?',
                hindi: '$count दस्तावेज़ हटाएँ?',
              ),
            ),
            content: Text(
              context.patramText(
                english:
                    'The selected documents will move to Trash and can be restored for 30 days.',
                hindi:
                    'चुने गए दस्तावेज़ ट्रैश में चले जाएँगे और 30 दिनों तक वापस लाए जा सकेंगे।',
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: Text(
                  context.patramText(english: 'Cancel', hindi: 'रद्द करें'),
                ),
              ),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: Text(
                  context.patramText(english: 'Delete', hindi: 'हटाएँ'),
                ),
              ),
            ],
          ),
        ) ??
        false;
  }
}

class _SelectionActions extends StatelessWidget {
  const _SelectionActions({
    required this.onShare,
    required this.onFavorite,
    required this.onDelete,
  });

  final VoidCallback onShare;
  final VoidCallback onFavorite;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          OutlinedButton.icon(
            onPressed: onShare,
            icon: const Icon(Icons.share_outlined),
            label: Text(
              context.patramText(english: 'Share', hindi: 'साझा करें'),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          OutlinedButton.icon(
            onPressed: onFavorite,
            icon: const Icon(Icons.star_outline_rounded),
            label: Text(
              context.patramText(english: 'Favorite', hindi: 'पसंदीदा'),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          OutlinedButton.icon(
            onPressed: onDelete,
            icon: const Icon(Icons.delete_outline_rounded),
            label: Text(context.patramText(english: 'Delete', hindi: 'हटाएँ')),
          ),
        ],
      ),
    );
  }
}

class _LibraryControls extends StatelessWidget {
  const _LibraryControls({required this.state, required this.controller});

  final LibraryState state;
  final LibraryController controller;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: LibraryFilter.values
                  .map((filter) {
                    final label = switch (filter) {
                      LibraryFilter.all => context.patramText(
                        english: 'All',
                        hindi: 'सभी',
                      ),
                      LibraryFilter.favorites => context.patramText(
                        english: 'Favorites',
                        hindi: 'पसंदीदा',
                      ),
                      LibraryFilter.recent => context.patramText(
                        english: 'Recent',
                        hindi: 'हाल के',
                      ),
                    };
                    return Padding(
                      padding: const EdgeInsets.only(right: AppSpacing.xs),
                      child: FilterChip(
                        label: Text(label),
                        selected: state.filter == filter,
                        onSelected: (_) => controller.setFilter(filter),
                      ),
                    );
                  })
                  .toList(growable: false),
            ),
          ),
        ),
        PopupMenuButton<LibrarySort>(
          tooltip: context.patramText(
            english: 'Sort documents',
            hindi: 'दस्तावेज़ क्रमबद्ध करें',
          ),
          initialValue: state.sort,
          onSelected: controller.setSort,
          icon: const Icon(Icons.sort_rounded),
          itemBuilder: (context) => [
            PopupMenuItem(
              value: LibrarySort.recentlyUpdated,
              child: Text(
                context.patramText(
                  english: 'Recently updated',
                  hindi: 'हाल में अपडेट किए गए',
                ),
              ),
            ),
            PopupMenuItem(
              value: LibrarySort.title,
              child: Text(
                context.patramText(english: 'Title', hindi: 'शीर्षक'),
              ),
            ),
            PopupMenuItem(
              value: LibrarySort.dateCreated,
              child: Text(
                context.patramText(
                  english: 'Date created',
                  hindi: 'बनाने की तारीख',
                ),
              ),
            ),
          ],
        ),
        IconButton(
          tooltip: state.view == LibraryView.list
              ? context.patramText(english: 'Grid view', hindi: 'ग्रिड दृश्य')
              : context.patramText(english: 'List view', hindi: 'सूची दृश्य'),
          onPressed: () => controller.setView(
            state.view == LibraryView.list
                ? LibraryView.grid
                : LibraryView.list,
          ),
          icon: Icon(
            state.view == LibraryView.list
                ? Icons.grid_view_rounded
                : Icons.view_list_rounded,
          ),
        ),
      ],
    );
  }
}
