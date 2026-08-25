import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:patram/app/theme/spacing.dart';
import 'package:patram/core/widgets/patram_app_bar.dart';
import 'package:patram/core/widgets/patram_scaffold.dart';
import 'package:patram/core/widgets/primary_button.dart';
import 'package:patram/core/widgets/secondary_button.dart';
import 'package:patram/core/widgets/section_header.dart';
import 'package:patram/features/developer_scanner_lab/domain/entities/developer_scanner_lab_models.dart';
import 'package:patram/features/developer_scanner_lab/presentation/providers/developer_scanner_lab_provider.dart';
import 'package:patram/features/developer_scanner_lab/presentation/providers/developer_scanner_lab_state.dart';
import 'package:patram/features/developer_scanner_lab/presentation/widgets/developer_scanner_lab_widgets.dart';

class DeveloperScannerLab extends ConsumerWidget {
  const DeveloperScannerLab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    assert(
      kDebugMode,
      'DeveloperScannerLab is available only in debug builds.',
    );
    if (!kDebugMode) return const SizedBox.shrink();
    final state = ref.watch(developerScannerLabControllerProvider);
    final controller = ref.read(developerScannerLabControllerProvider.notifier);
    ref.listen<String?>(
      developerScannerLabControllerProvider.select(
        (value) => value.exportDirectory,
      ),
      (previous, next) {
        if (next == null || next == previous) return;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(content: Text('Debug bundle exported\n$next')),
          );
      },
    );
    final source = state.source;
    final selectedBytes = state.filterPreviews[state.selectedFilter];
    return PatramScaffold(
      appBar: const PatramAppBar(title: 'Developer Scanner Lab'),
      constrainBody: false,
      maxBodyWidth: AppSpacing.maxWideContentWidth,
      body: Stack(
        children: [
          ListView(
            padding: const EdgeInsets.only(
              top: AppSpacing.md,
              bottom: AppSpacing.xxxl,
            ),
            children: [
              _LoadImagePanel(controller: controller),
              if (state.failure case final failure?) ...[
                const SizedBox(height: AppSpacing.md),
                MaterialBanner(
                  content: Text(failure),
                  actions: [
                    TextButton(
                      onPressed: controller.loadFromGallery,
                      child: const Text('Choose another image'),
                    ),
                  ],
                ),
              ],
              if (source != null) ...[
                const SizedBox(height: AppSpacing.xl),
                const SectionHeader(title: 'Geometry'),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.md,
                  runSpacing: AppSpacing.xs,
                  children: [
                    FilterChip(
                      label: const Text('Edge overlay'),
                      selected: state.showEdges,
                      onSelected: controller.setShowEdges,
                    ),
                    FilterChip(
                      label: const Text('Document mask'),
                      selected: state.showMask,
                      onSelected: controller.setShowMask,
                    ),
                    Chip(
                      avatar: const Icon(Icons.speed_rounded),
                      label: Text(
                        '${(state.confidence * 100).toStringAsFixed(1)}% · '
                        '${state.detectionTimeMs?.toStringAsFixed(0) ?? '—'} ms',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final geometry = DeveloperGeometryViewport(
                      state: state,
                      onOpenImage: (bytes) => _openImage(context, bytes),
                    );
                    final perspective = _PerspectiveResult(
                      bytes: state.perspectiveBytes,
                      onOpenImage: (bytes) => _openImage(context, bytes),
                    );
                    if (constraints.maxWidth < AppSpacing.expandedBreakpoint) {
                      return Column(
                        children: [
                          geometry,
                          const SizedBox(height: AppSpacing.md),
                          perspective,
                        ],
                      );
                    }
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: geometry),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(child: perspective),
                      ],
                    );
                  },
                ),
                const SizedBox(height: AppSpacing.xl),
                const SectionHeader(title: 'V3 pipeline stages'),
                const SizedBox(height: AppSpacing.sm),
                _DeveloperStageGrid(
                  stages: <String, Uint8List?>{
                    'Original': source.previewBytes,
                    'Illumination': state.illuminationBytes,
                    'Edge Map': state.edgeBytes,
                    'Document Mask': state.maskBytes,
                    'Candidate Contours': state.candidateContoursBytes,
                    'Winning Polygon': state.winningPolygonBytes,
                    'Perspective': state.perspectiveBytes,
                    'White': state.filterPreviews[DeveloperLabFilter.white],
                    'Magic Color':
                        state.filterPreviews[DeveloperLabFilter.magicColor],
                    'Ultra': state.filterPreviews[DeveloperLabFilter.ultra],
                    'OCR Input': state.ocrInputBytes,
                  },
                  onOpenImage: (bytes) => _openImage(context, bytes),
                ),
                if (state.candidates.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.md),
                  _CandidateDiagnostics(candidates: state.candidates),
                ],
                const SizedBox(height: AppSpacing.xl),
                const SectionHeader(title: 'Enhancement comparison'),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Original reference',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: AppSpacing.xs),
                GestureDetector(
                  onTap: () => _openImage(context, source.previewBytes),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 320),
                    child: Image.memory(
                      source.previewBytes,
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                DeveloperFilterGrid(
                  previews: state.filterPreviews,
                  times: state.enhancementTimesMs,
                  onSelected: controller.selectFilter,
                  onOpenImage: (bytes) => _openImage(context, bytes),
                ),
                if (selectedBytes != null &&
                    state.selectedFilter != DeveloperLabFilter.original) ...[
                  const SizedBox(height: AppSpacing.xl),
                  SectionHeader(
                    title: 'Before / After · ${state.selectedFilter.label}',
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  DeveloperBeforeAfter(
                    before: source.previewBytes,
                    after: selectedBytes,
                    afterLabel: state.selectedFilter.label,
                    aspectRatio: source.width / source.height,
                  ),
                ],
                const SizedBox(height: AppSpacing.xl),
                const SectionHeader(title: 'OCR'),
                const SizedBox(height: AppSpacing.sm),
                PrimaryButton(
                  label: 'Run OCR',
                  icon: Icons.text_snippet_outlined,
                  expand: false,
                  onPressed:
                      state.status == DeveloperScannerLabStatus.processing
                      ? null
                      : () => unawaited(controller.runOcr()),
                ),
                if (state.ocrText case final text?) ...[
                  const SizedBox(height: AppSpacing.md),
                  SelectableText(text),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Confidence: '
                    '${state.ocrConfidence == null ? 'Unavailable' : '${(state.ocrConfidence! * 100).toStringAsFixed(1)}%'} '
                    '· Language: '
                    '${state.ocrLanguages.isEmpty ? 'Unknown' : state.ocrLanguages.join(', ')} '
                    '· ${state.ocrTimeMs?.toStringAsFixed(0) ?? '—'} ms',
                  ),
                ],
                const SizedBox(height: AppSpacing.xl),
                const SectionHeader(title: 'Diagnostics'),
                const SizedBox(height: AppSpacing.sm),
                DeveloperDiagnosticsGrid(state: state),
                const SizedBox(height: AppSpacing.xl),
                _DeveloperControls(state: state, controller: controller),
                const SizedBox(height: AppSpacing.xl),
                const SectionHeader(title: 'Export'),
                const SizedBox(height: AppSpacing.sm),
                SecondaryButton(
                  label: 'Export Debug Bundle',
                  icon: Icons.file_download_outlined,
                  onPressed:
                      state.filterPreviews.length <
                          DeveloperLabFilter.values.length
                      ? null
                      : () => unawaited(controller.exportDebugBundle()),
                ),
                if (state.exportDirectory case final directory?) ...[
                  const SizedBox(height: AppSpacing.xs),
                  SelectableText('Debug bundle exported\n$directory'),
                ],
              ],
            ],
          ),
          if (state.status == DeveloperScannerLabStatus.loading ||
              state.status == DeveloperScannerLabStatus.processing)
            const LinearProgressIndicator(),
        ],
      ),
    );
  }

  Future<void> _openImage(BuildContext context, Uint8List bytes) {
    return showDialog<void>(
      context: context,
      useSafeArea: false,
      builder: (context) => Dialog.fullscreen(
        child: Stack(
          children: [
            Positioned.fill(
              child: InteractiveViewer(
                minScale: 0.5,
                maxScale: 8,
                child: Center(child: Image.memory(bytes, fit: BoxFit.contain)),
              ),
            ),
            Positioned(
              top: AppSpacing.md,
              right: AppSpacing.md,
              child: IconButton.filledTonal(
                tooltip: 'Close',
                onPressed: Navigator.of(context).pop,
                icon: const Icon(Icons.close_rounded),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

final class _DeveloperStageGrid extends StatelessWidget {
  const _DeveloperStageGrid({required this.stages, required this.onOpenImage});

  final Map<String, Uint8List?> stages;
  final ValueChanged<Uint8List> onOpenImage;

  @override
  Widget build(BuildContext context) {
    final entries = stages.entries.toList(growable: false);
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: AppSpacing.sm,
        mainAxisSpacing: AppSpacing.sm,
        childAspectRatio: 0.78,
      ),
      itemCount: entries.length,
      itemBuilder: (context, index) {
        final entry = entries[index];
        return Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: entry.value == null ? null : () => onOpenImage(entry.value!),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: ColoredBox(
                    color: Theme.of(context).colorScheme.surfaceContainerLowest,
                    child: entry.value == null
                        ? const Center(child: CircularProgressIndicator())
                        : Image.memory(entry.value!, fit: BoxFit.contain),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  child: Text(
                    entry.key,
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

final class _CandidateDiagnostics extends StatelessWidget {
  const _CandidateDiagnostics({required this.candidates});

  final List<DeveloperGeometryCandidateDiagnostic> candidates;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Candidate scoring',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: AppSpacing.xs),
            for (final indexed in candidates.take(8).indexed)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
                child: Text(
                  '#${indexed.$1 + 1}  '
                  '${(indexed.$2.score * 100).toStringAsFixed(1)}%  ·  '
                  'paper ${(indexed.$2.paperProbability * 100).toStringAsFixed(0)}%  ·  '
                  'text ${(indexed.$2.textDensity * 100).toStringAsFixed(1)}%  ·  '
                  'border ${(indexed.$2.borderConfidence * 100).toStringAsFixed(0)}%  ·  '
                  'stability ${(indexed.$2.temporalStability * 100).toStringAsFixed(0)}%  ·  '
                  '${indexed.$2.rejectionReason}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

final class _LoadImagePanel extends StatelessWidget {
  const _LoadImagePanel({required this.controller});

  final DeveloperScannerLabController controller;

  @override
  Widget build(BuildContext context) {
    return DragTarget<Object>(
      onWillAcceptWithDetails: (details) => _path(details.data) != null,
      onAcceptWithDetails: (details) {
        final path = _path(details.data);
        if (path != null) unawaited(controller.loadDroppedPath(path));
      },
      builder: (context, candidates, rejected) {
        return Card(
          color: candidates.isEmpty
              ? null
              : Theme.of(context).colorScheme.primaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              children: [
                const Icon(Icons.science_outlined, size: AppSpacing.hero),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Load one source image',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: AppSpacing.xs),
                const Text(
                  'The decoded bitmap is retained while geometry and filters are adjusted.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  alignment: WrapAlignment.center,
                  children: [
                    PrimaryButton(
                      label: 'Camera',
                      icon: Icons.camera_alt_outlined,
                      expand: false,
                      onPressed: () => unawaited(controller.loadFromCamera()),
                    ),
                    SecondaryButton(
                      label: 'Gallery',
                      icon: Icons.photo_library_outlined,
                      expand: false,
                      onPressed: () => unawaited(controller.loadFromGallery()),
                    ),
                  ],
                ),
                if (defaultTargetPlatform == TargetPlatform.windows ||
                    defaultTargetPlatform == TargetPlatform.macOS ||
                    defaultTargetPlatform == TargetPlatform.linux) ...[
                  const SizedBox(height: AppSpacing.md),
                  const Text('Drag and drop an image file here'),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  String? _path(Object value) {
    return switch (value) {
      final Uri uri when uri.scheme == 'file' => uri.toFilePath(),
      final String path when path.isNotEmpty => path,
      _ => null,
    };
  }
}

final class _PerspectiveResult extends StatelessWidget {
  const _PerspectiveResult({required this.bytes, required this.onOpenImage});

  final Uint8List? bytes;
  final ValueChanged<Uint8List> onOpenImage;

  @override
  Widget build(BuildContext context) {
    final value = bytes;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: AspectRatio(
        aspectRatio: 0.72,
        child: value == null
            ? const Center(child: Text('No confident perspective result'))
            : InkWell(
                onTap: () => onOpenImage(value),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.memory(value, fit: BoxFit.contain),
                    const Align(
                      alignment: Alignment.topLeft,
                      child: Padding(
                        padding: EdgeInsets.all(AppSpacing.sm),
                        child: Chip(label: Text('Perspective result')),
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

final class _DeveloperControls extends StatelessWidget {
  const _DeveloperControls({required this.state, required this.controller});

  final DeveloperScannerLabState state;
  final DeveloperScannerLabController controller;

  @override
  Widget build(BuildContext context) {
    final geometry = state.geometryControls;
    final enhancement = state.enhancementControls;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(title: 'Runtime controls'),
        ExpansionTile(
          title: const Text('Geometry'),
          children: [
            DeveloperControlSlider(
              label: 'Edge threshold',
              value: geometry.edgeThreshold,
              minimum: 0.5,
              maximum: 1.5,
              onChanged: (value) => controller.updateGeometry(
                geometry.copyWith(edgeThreshold: value),
              ),
            ),
            DeveloperControlSlider(
              label: 'Corner confidence',
              value: geometry.cornerConfidence,
              minimum: 0,
              maximum: 0.3,
              onChanged: (value) => controller.updateGeometry(
                geometry.copyWith(cornerConfidence: value),
              ),
            ),
            DeveloperControlSlider(
              label: 'Paper probability',
              value: geometry.paperProbability,
              minimum: 0,
              maximum: 0.5,
              onChanged: (value) => controller.updateGeometry(
                geometry.copyWith(paperProbability: value),
              ),
            ),
            DeveloperControlSlider(
              label: 'Aspect ratio weight',
              value: geometry.aspectRatioWeight,
              minimum: 0,
              maximum: 0.3,
              onChanged: (value) => controller.updateGeometry(
                geometry.copyWith(aspectRatioWeight: value),
              ),
            ),
            DeveloperControlSlider(
              label: 'Text evidence',
              value: geometry.textEvidenceWeight,
              minimum: 0,
              maximum: 0.5,
              onChanged: (value) => controller.updateGeometry(
                geometry.copyWith(textEvidenceWeight: value),
              ),
            ),
            DeveloperControlSlider(
              label: 'Background penalty',
              value: geometry.backgroundPenalty,
              minimum: 0,
              maximum: 2,
              onChanged: (value) => controller.updateGeometry(
                geometry.copyWith(backgroundPenalty: value),
              ),
            ),
          ],
        ),
        ExpansionTile(
          title: const Text('Magic Color'),
          children: [
            DeveloperControlSlider(
              label: 'Paper whiten',
              value: enhancement.magicPaperWhiten,
              minimum: 0,
              maximum: 1,
              onChanged: (value) =>
                  _magic(enhancement.copyWith(magicPaperWhiten: value)),
            ),
            DeveloperControlSlider(
              label: 'Adaptive contrast',
              value: enhancement.magicAdaptiveContrast,
              minimum: 0,
              maximum: 1,
              onChanged: (value) =>
                  _magic(enhancement.copyWith(magicAdaptiveContrast: value)),
            ),
            DeveloperControlSlider(
              label: 'Background cleanup',
              value: enhancement.magicBackgroundCleanup,
              minimum: 0,
              maximum: 1,
              onChanged: (value) =>
                  _magic(enhancement.copyWith(magicBackgroundCleanup: value)),
            ),
            DeveloperControlSlider(
              label: 'Saturation',
              value: enhancement.magicSaturation,
              minimum: 0,
              maximum: 1,
              onChanged: (value) =>
                  _magic(enhancement.copyWith(magicSaturation: value)),
            ),
          ],
        ),
        ExpansionTile(
          title: const Text('Ultra'),
          children: [
            DeveloperControlSlider(
              label: 'Text contrast',
              value: enhancement.ultraTextContrast,
              minimum: 0,
              maximum: 1,
              onChanged: (value) =>
                  _ultra(enhancement.copyWith(ultraTextContrast: value)),
            ),
            DeveloperControlSlider(
              label: 'Sharpening',
              value: enhancement.ultraSharpening,
              minimum: 0,
              maximum: 1,
              onChanged: (value) =>
                  _ultra(enhancement.copyWith(ultraSharpening: value)),
            ),
            DeveloperControlSlider(
              label: 'Faded text recovery',
              value: enhancement.ultraFadedTextRecovery,
              minimum: 0,
              maximum: 1,
              onChanged: (value) =>
                  _ultra(enhancement.copyWith(ultraFadedTextRecovery: value)),
            ),
            DeveloperControlSlider(
              label: 'Micro contrast',
              value: enhancement.ultraMicroContrast,
              minimum: 0,
              maximum: 1,
              onChanged: (value) =>
                  _ultra(enhancement.copyWith(ultraMicroContrast: value)),
            ),
            DeveloperControlSlider(
              label: 'Whitening',
              value: enhancement.ultraWhitening,
              minimum: 0,
              maximum: 1,
              onChanged: (value) =>
                  _ultra(enhancement.copyWith(ultraWhitening: value)),
            ),
            DeveloperControlSlider(
              label: 'Halo suppression',
              value: enhancement.ultraHaloSuppression,
              minimum: 0,
              maximum: 1,
              onChanged: (value) =>
                  _ultra(enhancement.copyWith(ultraHaloSuppression: value)),
            ),
          ],
        ),
      ],
    );
  }

  void _magic(DeveloperEnhancementControls controls) {
    controller.updateEnhancement(controls, DeveloperLabFilter.magicColor);
  }

  void _ultra(DeveloperEnhancementControls controls) {
    controller.updateEnhancement(controls, DeveloperLabFilter.ultra);
  }
}
