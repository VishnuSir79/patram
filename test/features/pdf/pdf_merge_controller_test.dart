import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patram/features/pdf/domain/repositories/pdf_merge_repository.dart';
import 'package:patram/features/pdf/presentation/providers/pdf_merge_provider.dart';
import 'package:patram/features/premium/presentation/providers/premium_provider.dart';

import '../premium/premium_test_doubles.dart';

void main() {
  test('Free cannot select or merge PDF sources', () async {
    final repository = _PdfMergeRepository();
    final container = ProviderContainer(
      overrides: [
        pdfMergeRepositoryProvider.overrideWithValue(repository),
        premiumAccessRepositoryProvider.overrideWithValue(
          StaticPremiumAccessRepository(premium: false),
        ),
      ],
    );
    addTearDown(container.dispose);

    await container.read(pdfMergeControllerProvider.notifier).select();

    final state = container.read(pdfMergeControllerProvider);
    expect(state.failureCode, 'premium_pdf_merge_required');
    expect(repository.selectCalls, 0);
  });

  test(
    'verified Premium selects, merges, and shares in source order',
    () async {
      final repository = _PdfMergeRepository();
      final container = ProviderContainer(
        overrides: [
          pdfMergeRepositoryProvider.overrideWithValue(repository),
          premiumAccessRepositoryProvider.overrideWithValue(
            StaticPremiumAccessRepository(premium: true),
          ),
        ],
      );
      addTearDown(container.dispose);
      final controller = container.read(pdfMergeControllerProvider.notifier);

      await controller.select();
      await controller.merge();
      await controller.share();

      final state = container.read(pdfMergeControllerProvider);
      expect(state.phase, PdfMergePhase.ready);
      expect(repository.mergedSources, [
        Uri.file('/first.pdf'),
        Uri.file('/second.pdf'),
      ]);
      expect(repository.shared, Uri.file('/merged.pdf'));
    },
  );
}

final class _PdfMergeRepository implements PdfMergeRepository {
  var selectCalls = 0;
  List<Uri>? mergedSources;
  Uri? shared;

  @override
  Future<void> clearTemporaryFiles() async {}

  @override
  Future<Uri> merge(List<Uri> sources) async {
    mergedSources = List.of(sources);
    return Uri.file('/merged.pdf');
  }

  @override
  Future<List<Uri>> selectSources() async {
    selectCalls += 1;
    return [Uri.file('/first.pdf'), Uri.file('/second.pdf')];
  }

  @override
  Future<void> share(Uri output) async {
    shared = output;
  }
}
