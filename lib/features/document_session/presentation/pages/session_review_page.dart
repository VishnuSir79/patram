import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:patram/app/theme/radius.dart';
import 'package:patram/app/theme/spacing.dart';
import 'package:patram/core/localization/patram_localizations.dart';
import 'package:patram/core/widgets/empty_state.dart';
import 'package:patram/core/widgets/patram_app_bar.dart';
import 'package:patram/core/widgets/patram_scaffold.dart';
import 'package:patram/core/widgets/primary_button.dart';
import 'package:patram/core/widgets/secondary_button.dart';
import 'package:patram/features/document_session/domain/entities/document_session_failure.dart';
import 'package:patram/features/document_session/domain/entities/scan_session.dart';
import 'package:patram/features/document_session/domain/entities/session_image.dart';
import 'package:patram/features/document_session/domain/repositories/session_image_repository.dart';
import 'package:patram/features/document_session/presentation/providers/document_session_provider.dart';
import 'package:patram/features/document_session/presentation/providers/document_session_state.dart';
import 'package:patram/features/document_session/presentation/widgets/session_image_view.dart';
import 'package:patram/features/document_session/presentation/widgets/session_page_actions.dart';
import 'package:patram/features/document_session/presentation/widgets/session_thumbnail_strip.dart';
import 'package:patram/features/image_enhancement/presentation/widgets/image_enhancement_sheet.dart';
import 'package:patram/features/premium/domain/entities/premium_entitlement.dart';
import 'package:patram/features/premium/presentation/providers/premium_provider.dart';

/// Reviews, orders, and reversibly adjusts pages before downstream processing.
class SessionReviewPage extends ConsumerStatefulWidget {
  /// Creates the session review page.
  const SessionReviewPage({
    required this.onAddPage,
    required this.onContinue,
    required this.onReplacePage,
    required this.onUpgrade,
    super.key,
  });

  /// Opens scanner capture for the session's remaining capacity.
  final VoidCallback onAddPage;

  /// Hands the approved session to the next application boundary.
  final ValueChanged<ScanSession> onContinue;

  /// Opens a one-page capture used to replace the selected page.
  final VoidCallback onReplacePage;

  /// Opens the Premium upgrade flow for locked page-editing operations.
  final VoidCallback onUpgrade;

  @override
  ConsumerState<SessionReviewPage> createState() => _SessionReviewPageState();
}

class _SessionReviewPageState extends ConsumerState<SessionReviewPage> {
  late final ScrollController _thumbnailController;

  @override
  void initState() {
    super.initState();
    final offset = ref.read(
      sessionReviewUiControllerProvider.select(
        (state) => state.thumbnailScrollOffset,
      ),
    );
    _thumbnailController = ScrollController(initialScrollOffset: offset)
      ..addListener(_storeScrollOffset);
  }

  @override
  void dispose() {
    _thumbnailController
      ..removeListener(_storeScrollOffset)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(documentSessionControllerProvider);
    final controller = ref.read(documentSessionControllerProvider.notifier);
    final session = state.session;
    final entitlement = ref.watch(premiumEntitlementProvider);
    final canInsert = entitlement.allows(PremiumFeature.insertPages);
    final canDelete = entitlement.allows(PremiumFeature.deletePages);
    final canReplace = entitlement.allows(PremiumFeature.replacePages);
    ref.listen<int>(
      documentSessionControllerProvider.select(
        (value) => value.session?.currentPageIndex ?? -1,
      ),
      (previous, next) {
        if (previous != next && next >= 0) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _ensureThumbnailVisible(next);
          });
        }
      },
    );

    return PatramScaffold(
      appBar: PatramAppBar(
        title: context.patramText(
          english: 'Review Pages',
          hindi: 'पृष्ठों की समीक्षा',
        ),
        actions: [
          IconButton(
            tooltip: context.patramText(
              english: 'Undo page change',
              hindi: 'पृष्ठ बदलाव वापस लें',
            ),
            onPressed: state.canUndo ? controller.undo : null,
            icon: const Icon(Icons.undo_rounded),
          ),
          IconButton(
            tooltip: context.patramText(
              english: 'Redo page change',
              hindi: 'पृष्ठ बदलाव फिर लागू करें',
            ),
            onPressed: state.canRedo ? controller.redo : null,
            icon: const Icon(Icons.redo_rounded),
          ),
        ],
      ),
      constrainBody: false,
      contentPadding: const EdgeInsets.all(AppSpacing.none),
      bottomNavigationBar: session == null || session.pages.isEmpty
          ? null
          : _SessionBottomActions(
              canAddPage: session.canAddPage,
              onAddPage: canInsert ? widget.onAddPage : widget.onUpgrade,
              onContinue: () => widget.onContinue(session),
            ),
      body: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
              controller.moveSelection(-1),
          const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
              controller.moveSelection(1),
          const SingleActivator(LogicalKeyboardKey.delete): () => canDelete
              ? unawaited(controller.removeCurrentPage())
              : widget.onUpgrade(),
        },
        child: Focus(
          autofocus: true,
          child: session == null || session.pages.isEmpty
              ? _ClearedSessionView(
                  canUndo: state.canUndo,
                  onUndo: controller.undo,
                  onAddPage: canInsert ? widget.onAddPage : widget.onUpgrade,
                )
              : _ActiveSessionView(
                  state: state,
                  session: session,
                  thumbnailController: _thumbnailController,
                  canInsert: canInsert,
                  canDelete: canDelete,
                  canReplace: canReplace,
                  onUpgrade: widget.onUpgrade,
                  onReplacePage: widget.onReplacePage,
                ),
        ),
      ),
    );
  }

  void _storeScrollOffset() {
    if (!_thumbnailController.hasClients) {
      return;
    }
    ref
        .read(sessionReviewUiControllerProvider.notifier)
        .setThumbnailScrollOffset(_thumbnailController.offset);
  }

  void _ensureThumbnailVisible(int index) {
    if (!_thumbnailController.hasClients) {
      return;
    }
    final itemExtent = AppSpacing.hero + AppSpacing.xl + AppSpacing.sm;
    final viewport = _thumbnailController.position.viewportDimension;
    final itemStart = index * itemExtent;
    final currentStart = _thumbnailController.offset;
    final currentEnd = currentStart + viewport;
    var target = currentStart;
    if (itemStart < currentStart) {
      target = itemStart;
    } else if (itemStart + itemExtent > currentEnd) {
      target = itemStart + itemExtent - viewport;
    }
    target = target.clamp(
      _thumbnailController.position.minScrollExtent,
      _thumbnailController.position.maxScrollExtent,
    );
    if (target != currentStart) {
      _thumbnailController.animateTo(
        target,
        duration: kThemeAnimationDuration,
        curve: Curves.easeOutCubic,
      );
    }
  }
}

class _ActiveSessionView extends ConsumerWidget {
  const _ActiveSessionView({
    required this.state,
    required this.session,
    required this.thumbnailController,
    required this.canInsert,
    required this.canDelete,
    required this.canReplace,
    required this.onUpgrade,
    required this.onReplacePage,
  });

  final DocumentSessionState state;
  final ScanSession session;
  final ScrollController thumbnailController;
  final bool canInsert;
  final bool canDelete;
  final bool canReplace;
  final VoidCallback onUpgrade;
  final VoidCallback onReplacePage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(documentSessionControllerProvider.notifier);
    final reviewUiController = ref.read(
      sessionReviewUiControllerProvider.notifier,
    );
    final currentPage = session.currentPage;
    if (currentPage == null) {
      return const SizedBox.shrink();
    }
    final pageNumber = session.currentPageIndex + 1;
    final canRestore =
        currentPage.processedImage != null ||
        currentPage.enhancementMetadata !=
            SessionEnhancementMetadata.original ||
        currentPage.rotationMetadata != SessionRotationMetadata.none;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.sm,
            AppSpacing.lg,
            AppSpacing.sm,
          ),
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    context.patramText(
                      english: 'Page $pageNumber of ${session.pages.length}',
                      hindi: 'पृष्ठ $pageNumber, कुल ${session.pages.length}',
                    ),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ),
              if (session.coverPageId == currentPage.pageId)
                const _CoverLabel(),
            ],
          ),
        ),
        if (state.failure case final failure?)
          _SessionFailureNotice(
            failure: failure,
            onDismiss: controller.clearFailure,
          ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerLowest,
                borderRadius: BorderRadius.circular(AppRadius.panel),
                border: Border.all(
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.panel),
                child: SessionImageView(
                  image: currentPage.currentPreviewImage,
                  variant: SessionImageVariant.preview,
                  quarterTurns: currentPage.rotationMetadata.quarterTurns,
                  semanticLabel: context.patramText(
                    english:
                        'Large preview of page $pageNumber of ${session.pages.length}',
                    hindi:
                        'पृष्ठ $pageNumber का बड़ा पूर्वावलोकन, कुल ${session.pages.length}',
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        SessionThumbnailStrip(
          session: session,
          scrollController: thumbnailController,
          onSelectPage: controller.selectPage,
          onReorder: controller.reorderPages,
          onReorderStart: (_) => reviewUiController.setReorderInProgress(true),
          onReorderEnd: (_) => reviewUiController.setReorderInProgress(false),
          onMovePage: (fromIndex, toIndex) {
            controller.reorderPages(fromIndex, toIndex);
          },
        ),
        const SizedBox(height: AppSpacing.sm),
        SessionPageActions(
          canDuplicate: session.canAddPage,
          canRestoreOriginal: canRestore,
          isCover: session.coverPageId == currentPage.pageId,
          onRotateLeft: controller.rotateCurrentPageLeft,
          onRotateRight: controller.rotateCurrentPageRight,
          onEnhance: () => _showEnhancementSheet(context),
          onDelete: canDelete
              ? () => unawaited(controller.removeCurrentPage())
              : onUpgrade,
          onDuplicate: canInsert
              ? () => unawaited(controller.duplicateCurrentPage())
              : onUpgrade,
          onReplace: canReplace ? onReplacePage : onUpgrade,
          onSetCover: controller.setCurrentPageAsCover,
          onRestoreOriginal: controller.restoreCurrentPageOriginal,
          onClearSession: controller.clearSession,
        ),
        const SizedBox(height: AppSpacing.sm),
      ],
    );
  }

  void _showEnhancementSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: BoxConstraints(
        maxWidth: AppSpacing.maxContentWidth,
        maxHeight: MediaQuery.sizeOf(context).height,
      ),
      builder: (context) => const FractionallySizedBox(
        heightFactor: 0.94,
        child: ImageEnhancementSheet(),
      ),
    );
  }
}

class _SessionBottomActions extends StatelessWidget {
  const _SessionBottomActions({
    required this.canAddPage,
    required this.onAddPage,
    required this.onContinue,
  });

  final bool canAddPage;
  final VoidCallback onAddPage;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.surface,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Wrap(
            alignment: WrapAlignment.end,
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              SecondaryButton(
                label: context.patramText(
                  english: 'Add Page',
                  hindi: 'पृष्ठ जोड़ें',
                ),
                icon: Icons.add_rounded,
                expand: false,
                onPressed: canAddPage ? onAddPage : null,
              ),
              PrimaryButton(
                label: context.patramText(
                  english: 'Continue',
                  hindi: 'जारी रखें',
                ),
                semanticLabel: context.patramText(
                  english: 'Continue with reviewed pages',
                  hindi: 'समीक्षित पृष्ठों के साथ जारी रखें',
                ),
                icon: Icons.arrow_forward_rounded,
                expand: false,
                onPressed: onContinue,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ClearedSessionView extends StatelessWidget {
  const _ClearedSessionView({
    required this.canUndo,
    required this.onUndo,
    required this.onAddPage,
  });

  final bool canUndo;
  final VoidCallback onUndo;
  final VoidCallback onAddPage;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: EmptyState(
        icon: Icons.collections_bookmark_outlined,
        title: context.patramText(
          english: 'No pages in this session',
          hindi: 'इस सत्र में कोई पृष्ठ नहीं है',
        ),
        message: context.patramText(
          english: 'Restore the previous session or add a page when ready.',
          hindi: 'पिछला सत्र वापस लाएँ या तैयार होने पर पृष्ठ जोड़ें।',
        ),
        action: canUndo
            ? SecondaryButton(
                label: context.patramText(
                  english: 'Undo clear',
                  hindi: 'हटाना वापस लें',
                ),
                icon: Icons.undo_rounded,
                onPressed: onUndo,
              )
            : PrimaryButton(
                label: context.patramText(
                  english: 'Add Page',
                  hindi: 'पृष्ठ जोड़ें',
                ),
                icon: Icons.add_rounded,
                onPressed: onAddPage,
              ),
      ),
    );
  }
}

class _CoverLabel extends StatelessWidget {
  const _CoverLabel();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      label: context.patramText(english: 'Cover page', hindi: 'मुखपृष्ठ'),
      child: ExcludeSemantics(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.tertiaryContainer,
            borderRadius: BorderRadius.circular(AppRadius.full),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.xxs,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.star_rounded,
                  size: AppSpacing.lg,
                  color: colors.onTertiaryContainer,
                ),
                const SizedBox(width: AppSpacing.xxs),
                Text(
                  context.patramText(english: 'Cover', hindi: 'मुखपृष्ठ'),
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: colors.onTertiaryContainer,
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

class _SessionFailureNotice extends StatelessWidget {
  const _SessionFailureNotice({required this.failure, required this.onDismiss});

  final DocumentSessionFailure failure;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final message = switch (failure.kind) {
      DocumentSessionFailureKind.pageLimitReached => context.patramText(
        english: 'This session already contains the maximum 25 pages.',
        hindi: 'इस सत्र में अधिकतम 25 पृष्ठ पहले से हैं।',
      ),
      DocumentSessionFailureKind.premiumRequired => context.patramText(
        english: 'This page-editing action requires Patram Premium.',
        hindi: 'इस पृष्ठ संपादन के लिए पत्रम् प्रीमियम आवश्यक है।',
      ),
      DocumentSessionFailureKind.imageUnavailable => context.patramText(
        english: 'This page preview is temporarily unavailable.',
        hindi: 'इस पृष्ठ का पूर्वावलोकन अभी उपलब्ध नहीं है।',
      ),
      _ => context.patramText(
        english: 'Patram could not apply that page change.',
        hindi: 'Patram यह पृष्ठ बदलाव लागू नहीं कर सका।',
      ),
    };
    return Semantics(
      liveRegion: true,
      child: Material(
        color: Theme.of(context).colorScheme.errorContainer,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            AppSpacing.lg,
            AppSpacing.xs,
            AppSpacing.xs,
            AppSpacing.xs,
          ),
          child: Row(
            children: [
              Expanded(child: Text(message)),
              IconButton(
                tooltip: context.patramText(
                  english: 'Dismiss message',
                  hindi: 'संदेश हटाएँ',
                ),
                onPressed: onDismiss,
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
