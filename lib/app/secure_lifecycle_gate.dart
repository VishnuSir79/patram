import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:patram/core/security/secure_storage.dart';
import 'package:patram/features/document_session/presentation/providers/document_session_provider.dart';
import 'package:patram/features/library/presentation/providers/library_provider.dart';
import 'package:patram/features/ocr/presentation/providers/ocr_provider.dart';
import 'package:patram/features/ocr_editor/presentation/providers/ocr_editor_provider.dart';
import 'package:patram/features/pdf/presentation/providers/pdf_export_provider.dart';
import 'package:patram/features/premium/presentation/providers/premium_provider.dart';
import 'package:patram/features/smart_id/presentation/providers/smart_id_provider.dart';

final class SecureLifecycleGate extends ConsumerStatefulWidget {
  const SecureLifecycleGate({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<SecureLifecycleGate> createState() =>
      _SecureLifecycleGateState();
}

final class _SecureLifecycleGateState extends ConsumerState<SecureLifecycleGate>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(
      ref
          .read(ocrEditorFileDataSourceProvider)
          .migrateAll()
          .onError((_, _) => null),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      ref.read(sessionImageRepositoryProvider).clearCache();
      unawaited(ref.read(secureStorageProvider).clearDecryptedFiles());
      return;
    }
    if (state == AppLifecycleState.resumed) {
      unawaited(
        ref.read(premiumControllerProvider.notifier).synchronize(silent: true),
      );
      ref.invalidate(fileLibraryRepositoryProvider);
      ref.invalidate(libraryRepositoryProvider);
      ref.invalidate(libraryControllerProvider);
      ref.invalidate(scanSessionRepositoryProvider);
      ref.invalidate(documentSessionControllerProvider);
      ref.invalidate(ocrResultRepositoryProvider);
      ref.invalidate(ocrControllerProvider);
      ref.invalidate(pdfExportControllerProvider);
      ref.invalidate(smartIdSessionRepositoryProvider);
      ref.invalidate(smartIdControllerProvider);
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
