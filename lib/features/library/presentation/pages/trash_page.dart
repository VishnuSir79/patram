import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:patram/app/theme/spacing.dart';
import 'package:patram/core/localization/patram_localizations.dart';
import 'package:patram/core/widgets/empty_state.dart';
import 'package:patram/core/widgets/error_view.dart';
import 'package:patram/core/widgets/loading_view.dart';
import 'package:patram/core/widgets/patram_app_bar.dart';
import 'package:patram/core/widgets/patram_scaffold.dart';
import 'package:patram/features/library/domain/entities/library_document.dart';
import 'package:patram/features/library/presentation/providers/trash_provider.dart';

final class TrashPage extends ConsumerWidget {
  const TrashPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trash = ref.watch(trashControllerProvider);
    return PatramScaffold(
      appBar: PatramAppBar(
        title: context.patramText(english: 'Trash', hindi: 'ट्रैश'),
      ),
      body: trash.when(
        loading: () => LoadingView(
          message: context.patramText(
            english: 'Opening Trash…',
            hindi: 'ट्रैश खोला जा रहा है…',
          ),
        ),
        error: (_, _) => ErrorView(
          title: context.patramText(
            english: 'Trash unavailable',
            hindi: 'ट्रैश उपलब्ध नहीं है',
          ),
          message: context.patramText(
            english: 'Deleted documents could not be opened.',
            hindi: 'हटाए गए दस्तावेज़ खोले नहीं जा सके।',
          ),
          retryLabel: context.patramText(
            english: 'Try Again',
            hindi: 'फिर प्रयास करें',
          ),
          onRetry: () => ref.invalidate(trashControllerProvider),
        ),
        data: (documents) => documents.isEmpty
            ? EmptyState(
                icon: Icons.delete_outline_rounded,
                title: context.patramText(
                  english: 'Trash is empty',
                  hindi: 'ट्रैश खाली है',
                ),
                message: context.patramText(
                  english:
                      'Deleted documents remain here for 30 days unless permanently erased.',
                  hindi:
                      'हटाए गए दस्तावेज़ स्थायी रूप से मिटाए जाने तक 30 दिनों तक यहाँ रहते हैं।',
                ),
              )
            : ListView.separated(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                itemCount: documents.length,
                separatorBuilder: (_, _) =>
                    const Divider(height: AppSpacing.lg),
                itemBuilder: (context, index) {
                  return _TrashDocumentTile(document: documents[index]);
                },
              ),
      ),
    );
  }
}

final class _TrashDocumentTile extends ConsumerWidget {
  const _TrashDocumentTile({required this.document});

  final LibraryDocument document;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(trashControllerProvider.notifier);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.description_outlined),
      title: Text(document.title),
      subtitle: Text(
        context.patramText(
          english: '${document.pageCount} pages',
          hindi: '${document.pageCount} पृष्ठ',
        ),
      ),
      trailing: PopupMenuButton<_TrashAction>(
        tooltip: context.patramText(english: 'Actions', hindi: 'कार्रवाइयाँ'),
        onSelected: (action) {
          switch (action) {
            case _TrashAction.restore:
              unawaited(controller.restore(document.documentId));
            case _TrashAction.deletePermanently:
              unawaited(_confirmPermanentDelete(context, controller));
          }
        },
        itemBuilder: (context) => [
          PopupMenuItem(
            value: _TrashAction.restore,
            child: Text(
              context.patramText(english: 'Restore', hindi: 'वापस लाएँ'),
            ),
          ),
          PopupMenuItem(
            value: _TrashAction.deletePermanently,
            child: Text(
              context.patramText(
                english: 'Delete permanently',
                hindi: 'स्थायी रूप से मिटाएँ',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmPermanentDelete(
    BuildContext context,
    TrashController controller,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          context.patramText(
            english: 'Delete permanently?',
            hindi: 'स्थायी रूप से मिटाएँ?',
          ),
        ),
        content: Text(
          context.patramText(
            english: 'This removes every encrypted page and cannot be undone.',
            hindi:
                'इससे हर एन्क्रिप्टेड पृष्ठ हट जाएगा और इसे वापस नहीं लाया जा सकता।',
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
            child: Text(context.patramText(english: 'Delete', hindi: 'मिटाएँ')),
          ),
        ],
      ),
    );
    if (confirmed ?? false) {
      await controller.deletePermanently(document.documentId);
    }
  }
}

enum _TrashAction { restore, deletePermanently }
