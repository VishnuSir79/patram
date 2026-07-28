import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:patram/features/document_session/domain/entities/scan_session.dart';
import 'package:patram/features/document_session/domain/entities/session_image.dart';
import 'package:patram/features/document_session/domain/entities/session_page.dart';
import 'package:patram/features/document_session/presentation/pages/session_review_page.dart';
import 'package:patram/features/document_session/presentation/providers/document_session_provider.dart';
import 'package:patram/features/encrypted_continuity/presentation/pages/encrypted_backup_page.dart';
import 'package:patram/features/library/domain/entities/library_document.dart';
import 'package:patram/features/library/presentation/pages/document_viewer_page.dart';
import 'package:patram/features/library/presentation/pages/library_page.dart';
import 'package:patram/features/library/presentation/pages/trash_page.dart';
import 'package:patram/features/library/presentation/providers/library_provider.dart';
import 'package:patram/features/ocr/presentation/pages/ocr_progress_page.dart';
import 'package:patram/features/ocr/presentation/providers/ocr_provider.dart';
import 'package:patram/features/ocr_editor/presentation/pages/ocr_editor_page.dart';
import 'package:patram/features/pdf/domain/entities/pdf_export.dart';
import 'package:patram/features/pdf/presentation/pages/pdf_export_page.dart';
import 'package:patram/features/pdf/presentation/pages/pdf_merge_page.dart';
import 'package:patram/features/pdf/presentation/providers/pdf_export_provider.dart';
import 'package:patram/features/premium/domain/entities/premium_entitlement.dart';
import 'package:patram/features/premium/presentation/pages/premium_page.dart';
import 'package:patram/features/premium/presentation/providers/premium_provider.dart';
import 'package:patram/features/scanner/domain/entities/prepared_page.dart';
import 'package:patram/features/scanner/presentation/pages/scanner_page.dart';
import 'package:patram/features/scanner/presentation/providers/scanner_provider.dart';
import 'package:patram/features/settings/presentation/pages/privacy_policy_page.dart';
import 'package:patram/features/settings/presentation/pages/settings_page.dart';
import 'package:patram/features/settings/presentation/pages/support_about_page.dart';
import 'package:patram/features/settings/presentation/providers/settings_provider.dart';
import 'package:patram/features/smart_id/domain/entities/smart_id_document.dart';
import 'package:patram/features/smart_id/presentation/pages/smart_id_crop_page.dart';
import 'package:patram/features/smart_id/presentation/pages/smart_id_preview_page.dart';
import 'package:patram/features/smart_id/presentation/pages/smart_id_review_page.dart';
import 'package:patram/features/smart_id/presentation/pages/smart_id_type_page.dart';
import 'package:patram/features/smart_id/presentation/providers/smart_id_provider.dart';
import 'package:patram/features/welcome/presentation/pages/privacy_onboarding_page.dart';
import 'package:patram/features/welcome/presentation/pages/welcome_page.dart';

enum AppRoute {
  welcome,
  privacyOnboarding,
  library,
  documentViewer,
  trash,
  scanner,
  sessionReview,
  ocr,
  ocrEditor,
  pdfExport,
  pdfMerge,
  settings,
  privacyPolicy,
  supportAbout,
  encryptedBackup,
  premium,
  smartIdType,
  smartIdReview,
  smartIdCrop,
  smartIdPreview,
}

final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    initialLocation: '/welcome',
    routes: [
      GoRoute(
        path: '/welcome',
        name: AppRoute.welcome.name,
        builder: (context, state) => WelcomePage(
          onContinue: () {
            context.pushNamed(AppRoute.privacyOnboarding.name);
          },
          onCompleted: () {
            context.goNamed(AppRoute.library.name);
          },
        ),
      ),
      GoRoute(
        path: '/welcome/privacy',
        name: AppRoute.privacyOnboarding.name,
        builder: (context, state) => PrivacyOnboardingPage(
          onAccepted: () {
            context.goNamed(AppRoute.library.name);
          },
          onEncryptedBackup: () {
            _openPremiumFeature(
              context,
              ref,
              PremiumFeature.encryptedBackup,
              AppRoute.encryptedBackup,
            );
          },
        ),
      ),
      GoRoute(
        path: '/library',
        name: AppRoute.library.name,
        builder: (context, state) => LibraryPage(
          onOpenDocument: (document) {
            context.pushNamed(AppRoute.documentViewer.name, extra: document);
          },
          onTrash: () => context.pushNamed(AppRoute.trash.name),
          onSmartId: () => context.pushNamed(AppRoute.smartIdType.name),
          onSettings: () => context.pushNamed(AppRoute.settings.name),
          onScanDocument: () {
            final active = ref.read(documentSessionControllerProvider);
            if (active.session != null || active.canUndo) {
              context.pushNamed(AppRoute.sessionReview.name);
            } else {
              final entitlement = ref
                  .read(premiumControllerProvider)
                  .entitlement;
              context.pushNamed(
                AppRoute.scanner.name,
                extra: _ScannerRouteIntent.newSession(
                  entitlement.allows(PremiumFeature.unlimitedPages)
                      ? ScanSession.unlimitedPages
                      : ScanSession.maximumPages,
                ),
              );
            }
          },
        ),
      ),
      GoRoute(
        path: '/library/document',
        name: AppRoute.documentViewer.name,
        redirect: (context, state) =>
            state.extra is LibraryDocument ? null : '/library',
        builder: (context, state) =>
            DocumentViewerPage(document: state.extra! as LibraryDocument),
      ),
      GoRoute(
        path: '/library/trash',
        name: AppRoute.trash.name,
        builder: (context, state) => const TrashPage(),
      ),
      GoRoute(
        path: '/scan',
        name: AppRoute.scanner.name,
        builder: (context, state) {
          final intent = state.extra is _ScannerRouteIntent
              ? state.extra! as _ScannerRouteIntent
              : const _ScannerRouteIntent.newSession(ScanSession.maximumPages);
          return ProviderScope(
            overrides: [
              scannerPageLimitProvider.overrideWithValue(intent.pageLimit),
              scannerRecoveryScopeProvider.overrideWithValue(
                intent.smartIdSide == null ? 'document' : 'smart_id',
              ),
            ],
            child: ScannerPage(
              onSessionReady: (pages) async {
                if (intent.smartIdSide case final side?) {
                  if (pages.length != 1) {
                    return;
                  }
                  final accepted = await ref
                      .read(smartIdControllerProvider.notifier)
                      .acceptPreparedSide(side, pages.single);
                  if (!accepted || !context.mounted) {
                    return;
                  }
                  if (intent.returnToSmartIdReview) {
                    context.pop();
                  } else {
                    context.pushReplacementNamed(AppRoute.smartIdReview.name);
                  }
                  return;
                }
                final inputs = pages
                    .map(_sessionInputFromPreparedPage)
                    .toList(growable: false);
                final controller = ref.read(
                  documentSessionControllerProvider.notifier,
                );
                if (intent.appendToExisting) {
                  await controller.appendPages(inputs);
                  if (context.mounted) {
                    context.pop();
                  }
                } else if (intent.replaceExisting && inputs.length == 1) {
                  await controller.replaceCurrentPage(inputs.single);
                  if (context.mounted) {
                    context.pop();
                  }
                } else {
                  await controller.startSession(
                    inputs,
                    pageLimit: intent.pageLimit,
                  );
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
          onReplacePage: () {
            context.pushNamed(
              AppRoute.scanner.name,
              extra: const _ScannerRouteIntent.replacePage(),
            );
          },
          onContinue: (session) {
            unawaited(ref.read(ocrControllerProvider.notifier).start(session));
            context.pushNamed(AppRoute.ocr.name);
          },
          onUpgrade: () => context.pushNamed(AppRoute.premium.name),
        ),
      ),
      GoRoute(
        path: '/scan/review/ocr',
        name: AppRoute.ocr.name,
        builder: (context, state) => OcrProgressPage(
          onReviewText: () {
            context.pushNamed(AppRoute.ocrEditor.name);
          },
          onCreatePdf: () {
            final session = ref.read(documentSessionControllerProvider).session;
            if (session == null || session.pages.isEmpty) {
              return;
            }
            ref.read(pdfExportControllerProvider.notifier).prepare(session);
            context.pushNamed(AppRoute.pdfExport.name);
          },
          onBackToPages: context.pop,
          onUpgrade: () => context.pushNamed(AppRoute.premium.name),
        ),
      ),
      GoRoute(
        path: '/scan/review/ocr/edit',
        name: AppRoute.ocrEditor.name,
        builder: (context, state) {
          final session = ref.read(documentSessionControllerProvider).session;
          return OcrEditorPage(
            sessionId: session?.sessionId ?? '',
            onSaveToLibrary: (document) async {
              try {
                await ref
                    .read(libraryControllerProvider.notifier)
                    .saveFromOcr(document);
                if (context.mounted) {
                  context.goNamed(AppRoute.library.name);
                }
              } on Object {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('The document could not be saved.'),
                    ),
                  );
                }
              }
            },
            onCreatePdf: () {
              final active = ref
                  .read(documentSessionControllerProvider)
                  .session;
              if (active == null || active.pages.isEmpty) {
                return;
              }
              ref.read(pdfExportControllerProvider.notifier).prepare(active);
              context.pushNamed(AppRoute.pdfExport.name);
            },
          );
        },
      ),
      GoRoute(
        path: '/scan/review/ocr/pdf',
        name: AppRoute.pdfExport.name,
        builder: (context, state) => PdfExportPage(
          onBack: context.pop,
          onUpgrade: () => context.pushNamed(AppRoute.premium.name),
        ),
      ),
      GoRoute(
        path: '/settings',
        name: AppRoute.settings.name,
        builder: (context, state) => SettingsPage(
          onPrivacyPolicy: () {
            context.pushNamed(AppRoute.privacyPolicy.name);
          },
          onSupportAbout: () {
            context.pushNamed(AppRoute.supportAbout.name);
          },
          onEncryptedBackup: () {
            _openPremiumFeature(
              context,
              ref,
              PremiumFeature.encryptedBackup,
              AppRoute.encryptedBackup,
            );
          },
          onPremium: () {
            context.pushNamed(AppRoute.premium.name);
          },
          onPdfMerge: () {
            _openPremiumFeature(
              context,
              ref,
              PremiumFeature.pdfMerge,
              AppRoute.pdfMerge,
            );
          },
          onErased: () {
            context.goNamed(AppRoute.welcome.name);
          },
        ),
      ),
      GoRoute(
        path: '/settings/backup',
        name: AppRoute.encryptedBackup.name,
        builder: (context, state) => const EncryptedBackupPage(),
      ),
      GoRoute(
        path: '/premium',
        name: AppRoute.premium.name,
        builder: (context, state) => const PremiumPage(),
      ),
      GoRoute(
        path: '/pdf/merge',
        name: AppRoute.pdfMerge.name,
        builder: (context, state) => const PdfMergePage(),
      ),
      GoRoute(
        path: '/settings/privacy',
        name: AppRoute.privacyPolicy.name,
        builder: (context, state) => const PrivacyPolicyPage(),
      ),
      GoRoute(
        path: '/settings/support',
        name: AppRoute.supportAbout.name,
        builder: (context, state) => SupportAboutPage(
          packageInfo: ref.read(settingsControllerProvider).packageInfo,
          onPrivacyPolicy: () {
            context.pushNamed(AppRoute.privacyPolicy.name);
          },
        ),
      ),
      GoRoute(
        path: '/smart-id',
        name: AppRoute.smartIdType.name,
        builder: (context, state) => SmartIdTypePage(
          onSelected: (type) {
            unawaited(() async {
              await ref.read(smartIdControllerProvider.notifier).start(type);
              if (context.mounted) {
                context.pushReplacementNamed(
                  AppRoute.scanner.name,
                  extra: const _ScannerRouteIntent.smartIdFront(),
                );
              }
            }());
          },
        ),
      ),
      GoRoute(
        path: '/smart-id/review',
        name: AppRoute.smartIdReview.name,
        builder: (context, state) => SmartIdReviewPage(
          onScanSide: (side) {
            context.pushNamed(
              AppRoute.scanner.name,
              extra: _ScannerRouteIntent.smartIdSide(side),
            );
          },
          onRecrop: (side) async {
            final ready = await ref
                .read(smartIdControllerProvider.notifier)
                .beginRecrop(side);
            if (ready && context.mounted) {
              unawaited(context.pushNamed(AppRoute.smartIdCrop.name));
            }
          },
          onPreviewReady: () => context.pushNamed(AppRoute.smartIdPreview.name),
          onUpgrade: () => context.pushNamed(AppRoute.premium.name),
        ),
      ),
      GoRoute(
        path: '/smart-id/review/recrop',
        name: AppRoute.smartIdCrop.name,
        builder: (context, state) => SmartIdCropPage(onFinished: context.pop),
      ),
      GoRoute(
        path: '/smart-id/review/preview',
        name: AppRoute.smartIdPreview.name,
        builder: (context, state) => SmartIdPreviewPage(
          onBack: context.pop,
          onExport: () {
            final smartId = ref.read(smartIdControllerProvider);
            final session = smartId.session;
            final composition = smartId.composition;
            if (session == null || composition == null) {
              return;
            }
            ref
                .read(pdfExportControllerProvider.notifier)
                .prepareApprovedSources(
                  sessionId: session.sessionId,
                  sources: [
                    PdfPageSource(
                      pageId: composition.compositionId,
                      pageIndex: 0,
                      imageUri: composition.image.uri,
                      pixelWidth: composition.image.width,
                      pixelHeight: composition.image.height,
                      rotationDegrees: 0,
                      searchText: null,
                    ),
                  ],
                  configuration: PdfExportConfiguration.defaults.copyWith(
                    paperSize: PdfPaperSize.a4,
                    marginMillimeters: 0,
                    compression: PdfCompressionPreset.low,
                    contentMode: PdfContentMode.imageOnly,
                  ),
                  fileName: 'Patram-${session.specification.type.name}-ID.pdf',
                  configurationLocked: true,
                );
            context.pushNamed(AppRoute.pdfExport.name);
          },
        ),
      ),
    ],
  );

  ref.onDispose(router.dispose);
  return router;
});

final class _ScannerRouteIntent {
  const _ScannerRouteIntent.newSession(this.pageLimit)
    : assert(pageLimit > 0 && pageLimit <= ScanSession.unlimitedPages),
      appendToExisting = false,
      replaceExisting = false,
      smartIdSide = null,
      returnToSmartIdReview = false;

  const _ScannerRouteIntent.addPages(this.pageLimit)
    : assert(pageLimit > 0 && pageLimit <= ScanSession.unlimitedPages),
      appendToExisting = true,
      replaceExisting = false,
      smartIdSide = null,
      returnToSmartIdReview = false;

  const _ScannerRouteIntent.replacePage()
    : appendToExisting = false,
      replaceExisting = true,
      pageLimit = 1,
      smartIdSide = null,
      returnToSmartIdReview = false;

  const _ScannerRouteIntent.smartIdFront()
    : appendToExisting = false,
      replaceExisting = false,
      pageLimit = 1,
      smartIdSide = SmartIdSide.front,
      returnToSmartIdReview = false;

  const _ScannerRouteIntent.smartIdSide(this.smartIdSide)
    : appendToExisting = false,
      replaceExisting = false,
      pageLimit = 1,
      returnToSmartIdReview = true;

  final bool appendToExisting;
  final bool replaceExisting;
  final int pageLimit;

  final SmartIdSide? smartIdSide;

  final bool returnToSmartIdReview;
}

void _openPremiumFeature(
  BuildContext context,
  Ref ref,
  PremiumFeature feature,
  AppRoute destination,
) {
  final entitlement = ref.read(premiumControllerProvider).entitlement;
  context.pushNamed(
    entitlement.allows(feature) ? destination.name : AppRoute.premium.name,
  );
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
