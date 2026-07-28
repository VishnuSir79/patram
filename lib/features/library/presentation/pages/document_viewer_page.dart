import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:patram/app/theme/spacing.dart';
import 'package:patram/core/localization/patram_localizations.dart';
import 'package:patram/core/widgets/patram_app_bar.dart';
import 'package:patram/core/widgets/patram_scaffold.dart';
import 'package:patram/features/document_session/domain/repositories/session_image_repository.dart';
import 'package:patram/features/document_session/presentation/widgets/session_image_view.dart';
import 'package:patram/features/library/domain/entities/library_document.dart';
import 'package:patram/features/library/presentation/providers/library_provider.dart';

final class DocumentViewerPage extends ConsumerStatefulWidget {
  const DocumentViewerPage({required this.document, super.key});

  final LibraryDocument document;

  @override
  ConsumerState<DocumentViewerPage> createState() => _DocumentViewerPageState();
}

final class _DocumentViewerPageState extends ConsumerState<DocumentViewerPage> {
  final _controller = PageController();
  var _pageIndex = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final page = widget.document.pages[_pageIndex];
    return PatramScaffold(
      appBar: PatramAppBar(
        title: widget.document.title,
        actions: [
          IconButton(
            tooltip: context.patramText(
              english: 'Share document images',
              hindi: 'दस्तावेज़ की छवियाँ साझा करें',
            ),
            icon: const Icon(Icons.image_outlined),
            onPressed: () => unawaited(_shareImages()),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: PageView.builder(
              controller: _controller,
              itemCount: widget.document.pages.length,
              onPageChanged: (value) => setState(() => _pageIndex = value),
              itemBuilder: (context, index) {
                final item = widget.document.pages[index];
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                  child: SessionImageView(
                    image: item.approvedImage,
                    variant: SessionImageVariant.preview,
                    quarterTurns: item.rotationQuarterTurns,
                    semanticLabel: context.patramText(
                      english:
                          'Page ${index + 1} of ${widget.document.pageCount}',
                      hindi:
                          'पृष्ठ ${index + 1}, कुल ${widget.document.pageCount}',
                    ),
                  ),
                );
              },
            ),
          ),
          Text(
            context.patramText(
              english: 'Page ${_pageIndex + 1} of ${widget.document.pageCount}',
              hindi:
                  'पृष्ठ ${_pageIndex + 1}, कुल ${widget.document.pageCount}',
            ),
            style: Theme.of(context).textTheme.labelLarge,
          ),
          const SizedBox(height: AppSpacing.sm),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: Text(
              context.patramText(
                english: 'Document text',
                hindi: 'दस्तावेज़ का पाठ',
              ),
            ),
            children: [
              SelectableText(
                page.ocrText.isEmpty
                    ? context.patramText(
                        english: 'No text on this page.',
                        hindi: 'इस पृष्ठ पर कोई पाठ नहीं है।',
                      )
                    : page.ocrText,
              ),
              const SizedBox(height: AppSpacing.md),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _shareImages() async {
    try {
      await ref
          .read(imageExportRepositoryProvider)
          .shareDocumentImages(widget.document);
    } on Object {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.patramText(
              english: 'Document images could not be shared.',
              hindi: 'दस्तावेज़ की छवियाँ साझा नहीं की जा सकीं।',
            ),
          ),
        ),
      );
    }
  }
}
