import 'package:flutter/material.dart';
import 'package:patram/app/theme/radius.dart';
import 'package:patram/app/theme/spacing.dart';
import 'package:patram/features/document_session/domain/entities/scan_session.dart';
import 'package:patram/features/document_session/presentation/widgets/session_thumbnail.dart';

/// Lazy horizontal thumbnail strip with long-press drag reordering.
class SessionThumbnailStrip extends StatelessWidget {
  /// Creates the strip.
  const SessionThumbnailStrip({
    required this.session,
    required this.scrollController,
    required this.onSelectPage,
    required this.onReorder,
    required this.onReorderStart,
    required this.onReorderEnd,
    required this.onMovePage,
    super.key,
  });

  /// Current session snapshot.
  final ScanSession session;

  /// Restorable viewport controller owned by the review page.
  final ScrollController scrollController;

  /// Selects a stable page identity.
  final ValueChanged<String> onSelectPage;

  /// Applies ReorderableListView insertion indexes.
  final void Function(int oldIndex, int newIndex) onReorder;

  /// Announces the beginning of reorder mode.
  final ValueChanged<int> onReorderStart;

  /// Announces completion of reorder mode.
  final ValueChanged<int> onReorderEnd;

  /// Moves a page one position for accessible custom actions.
  final void Function(int fromIndex, int toIndex) onMovePage;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: AppSpacing.hero + AppSpacing.target,
      child: ReorderableListView.builder(
        scrollDirection: Axis.horizontal,
        scrollController: scrollController,
        buildDefaultDragHandles: false,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        itemCount: session.pages.length,
        onReorderItem: onReorder,
        onReorderStart: onReorderStart,
        onReorderEnd: onReorderEnd,
        proxyDecorator: (child, index, animation) {
          return AnimatedBuilder(
            animation: animation,
            child: child,
            builder: (context, child) {
              final value = Curves.easeOut.transform(animation.value);
              return Transform.scale(
                scale: 1 + (value * 0.04),
                child: Material(
                  elevation: AppSpacing.xxs * value,
                  borderRadius: BorderRadius.circular(AppRadius.control),
                  child: child,
                ),
              );
            },
          );
        },
        itemBuilder: (context, index) {
          final page = session.pages[index];
          return Padding(
            key: ValueKey(page.pageId),
            padding: const EdgeInsetsDirectional.only(end: AppSpacing.sm),
            child: ReorderableDelayedDragStartListener(
              index: index,
              child: SessionThumbnail(
                page: page,
                index: index,
                totalPages: session.pages.length,
                isSelected: page.pageId == session.currentPageId,
                isCover: page.pageId == session.coverPageId,
                onSelected: () => onSelectPage(page.pageId),
                onMoveEarlier: index > 0
                    ? () => onMovePage(index, index - 1)
                    : null,
                onMoveLater: index < session.pages.length - 1
                    ? () => onMovePage(index, index + 1)
                    : null,
              ),
            ),
          );
        },
      ),
    );
  }
}
