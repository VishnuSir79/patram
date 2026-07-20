import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:patram/features/document_session/domain/entities/scan_session.dart';
import 'package:patram/features/document_session/domain/entities/session_image.dart';
import 'package:patram/features/document_session/domain/entities/session_page.dart';
import 'package:patram/features/document_session/presentation/pages/session_review_page.dart';
import 'package:patram/features/document_session/presentation/providers/document_session_provider.dart';
import 'package:patram/features/library/presentation/pages/library_page.dart';
import 'package:patram/features/scanner/domain/entities/prepared_page.dart';
import 'package:patram/features/scanner/presentation/pages/scanner_page.dart';
import 'package:patram/features/scanner/presentation/providers/scanner_provider.dart';

enum AppRoute { library, scanner, sessionReview }

final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    initialLocation: '/library',
    routes: [
      GoRoute(
        path: '/library',
        name: AppRoute.library.name,
        builder: (context, state) => LibraryPage(
          onScanDocument: () {
            final active = ref.read(documentSessionControllerProvider);
            if (active.session != null || active.canUndo) {
              context.pushNamed(AppRoute.sessionReview.name);
            } else {
              context.pushNamed(
                AppRoute.scanner.name,
                extra: const _ScannerRouteIntent.newSession(),
              );
            }
          },
        ),
      ),
      GoRoute(
        path: '/scan',
        name: AppRoute.scanner.name,
        builder: (context, state) {
          final intent = state.extra is _ScannerRouteIntent
              ? state.extra! as _ScannerRouteIntent
              : const _ScannerRouteIntent.newSession();
          return ProviderScope(
            overrides: [
              scannerPageLimitProvider.overrideWithValue(intent.pageLimit),
            ],
            child: ScannerPage(
              onSessionReady: (pages) async {
                final inputs = pages
                    .map(_sessionInputFromPreparedPage)
                    .toList(growable: false);
                final controller = ref.read(
                  documentSessionControllerProvider.notifier,
                );
                if (intent.appendToExisting) {
                  controller.appendPages(inputs);
                  if (context.mounted) {
                    context.pop();
                  }
                } else {
                  controller.startSession(inputs);
                  if (context.mounted) {
                    context.pushReplacementNamed(AppRoute.sessionReview.name);
                  }
                }
              },
            ),
          );
        },
      ),
      GoRoute(
        path: '/scan/review',
        name: AppRoute.sessionReview.name,
        builder: (context, state) => SessionReviewPage(
          onAddPage: () {
            final session = ref.read(documentSessionControllerProvider).session;
            final remaining =
                session?.remainingCapacity ?? ScanSession.maximumPages;
            if (remaining > 0) {
              context.pushNamed(
                AppRoute.scanner.name,
                extra: _ScannerRouteIntent.addPages(remaining),
              );
            }
          },
          onContinue: (session) => context.pop(session),
        ),
      ),
    ],
  );

  ref.onDispose(router.dispose);
  return router;
});

final class _ScannerRouteIntent {
  const _ScannerRouteIntent.newSession()
    : appendToExisting = false,
      pageLimit = ScanSession.maximumPages;

  const _ScannerRouteIntent.addPages(this.pageLimit)
    : assert(pageLimit > 0 && pageLimit <= ScanSession.maximumPages),
      appendToExisting = true;

  final bool appendToExisting;
  final int pageLimit;
}

NewSessionPage _sessionInputFromPreparedPage(PreparedPage page) {
  final originalUri = page.originalUri;
  final originalSize = page.originalImageSize;
  final corners = page.cropCorners;
  if (originalUri == null || originalSize == null || corners == null) {
    throw StateError('A scanner-approved page has incomplete provenance.');
  }
  return NewSessionPage(
    originalImage: SessionImageReference(
      uri: originalUri,
      width: originalSize.width,
      height: originalSize.height,
    ),
    processedImage: SessionImageReference(
      uri: page.uri,
      width: page.imageSize.width,
      height: page.imageSize.height,
    ),
    cropMetadata: SessionCropMetadata(
      corners: corners.points
          .map((point) => SessionCropPoint(x: point.x, y: point.y))
          .toList(growable: false),
      sourceQuarterTurns: page.cropQuarterTurns,
    ),
  );
}
