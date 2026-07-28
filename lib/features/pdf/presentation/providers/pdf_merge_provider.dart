import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:patram/features/pdf/data/repositories/android_pdf_merge_repository.dart';
import 'package:patram/features/pdf/domain/repositories/pdf_merge_repository.dart';
import 'package:patram/features/premium/domain/entities/premium_entitlement.dart';
import 'package:patram/features/premium/presentation/providers/premium_provider.dart';

enum PdfMergePhase { empty, selected, merging, ready, sharing, failed }

final class PdfMergeState {
  const PdfMergeState({
    required this.phase,
    required this.sources,
    required this.output,
    required this.failureCode,
  });

  const PdfMergeState.empty()
    : phase = PdfMergePhase.empty,
      sources = const [],
      output = null,
      failureCode = null;

  final PdfMergePhase phase;
  final List<Uri> sources;
  final Uri? output;
  final String? failureCode;
}

final pdfMergeRepositoryProvider = Provider<PdfMergeRepository>((ref) {
  return const AndroidPdfMergeRepository();
});

final pdfMergeControllerProvider =
    NotifierProvider.autoDispose<PdfMergeController, PdfMergeState>(
      PdfMergeController.new,
    );

final class PdfMergeController extends Notifier<PdfMergeState> {
  late final PdfMergeRepository _repository;

  @override
  PdfMergeState build() {
    _repository = ref.watch(pdfMergeRepositoryProvider);
    return const PdfMergeState.empty();
  }

  Future<void> select() async {
    if (!await _allowsMerge()) {
      _fail('premium_pdf_merge_required');
      return;
    }
    try {
      final sources = await _repository.selectSources();
      if (!ref.mounted || sources.isEmpty) {
        return;
      }
      state = PdfMergeState(
        phase: PdfMergePhase.selected,
        sources: sources,
        output: null,
        failureCode: sources.length < 2 ? 'pdf_merge_two_required' : null,
      );
    } on Object {
      _fail('pdf_merge_selection_failed');
    }
  }

  Future<void> merge() async {
    if (state.sources.length < 2 || !await _allowsMerge()) {
      _fail(
        state.sources.length < 2
            ? 'pdf_merge_two_required'
            : 'premium_pdf_merge_required',
      );
      return;
    }
    state = PdfMergeState(
      phase: PdfMergePhase.merging,
      sources: state.sources,
      output: null,
      failureCode: null,
    );
    try {
      final output = await _repository.merge(state.sources);
      if (ref.mounted) {
        state = PdfMergeState(
          phase: PdfMergePhase.ready,
          sources: state.sources,
          output: output,
          failureCode: null,
        );
      }
    } on Object {
      _fail('pdf_merge_failed');
    }
  }

  Future<void> share() async {
    final output = state.output;
    if (output == null || !await _allowsMerge()) {
      _fail('premium_pdf_merge_required');
      return;
    }
    state = PdfMergeState(
      phase: PdfMergePhase.sharing,
      sources: state.sources,
      output: output,
      failureCode: null,
    );
    try {
      await _repository.share(output);
      if (ref.mounted) {
        state = PdfMergeState(
          phase: PdfMergePhase.ready,
          sources: state.sources,
          output: output,
          failureCode: null,
        );
      }
    } on Object {
      _fail('pdf_merge_share_failed');
    }
  }

  Future<bool> _allowsMerge() async {
    final entitlement = await ref.read(premiumAccessRepositoryProvider).read();
    return entitlement.allows(PremiumFeature.pdfMerge);
  }

  void _fail(String code) {
    if (ref.mounted) {
      state = PdfMergeState(
        phase: PdfMergePhase.failed,
        sources: state.sources,
        output: state.output,
        failureCode: code,
      );
    }
  }
}
