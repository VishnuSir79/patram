import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:patram/features/developer_scanner_lab/data/developer_scanner_lab_gateway.dart';
import 'package:patram/features/developer_scanner_lab/domain/entities/developer_scanner_lab_models.dart';
import 'package:patram/features/developer_scanner_lab/presentation/providers/developer_scanner_lab_state.dart';

final developerScannerLabGatewayProvider =
    Provider.autoDispose<DeveloperScannerLabGateway>((ref) {
      return PlatformDeveloperScannerLabGateway();
    });

final developerScannerLabControllerProvider =
    NotifierProvider.autoDispose<
      DeveloperScannerLabController,
      DeveloperScannerLabState
    >(DeveloperScannerLabController.new);

final class DeveloperScannerLabController
    extends Notifier<DeveloperScannerLabState> {
  late DeveloperScannerLabGateway _gateway;
  Timer? _geometryDebounce;
  Timer? _magicDebounce;
  Timer? _ultraDebounce;
  var _generation = 0;

  @override
  DeveloperScannerLabState build() {
    _gateway = ref.watch(developerScannerLabGatewayProvider);
    ref.onDispose(() {
      _generation += 1;
      _geometryDebounce?.cancel();
      _magicDebounce?.cancel();
      _ultraDebounce?.cancel();
      unawaited(_gateway.clear());
    });
    return DeveloperScannerLabState.initial();
  }

  Future<void> loadFromCamera() async {
    await _pickAndLoad(_gateway.pickCameraImage);
  }

  Future<void> loadFromGallery() async {
    await _pickAndLoad(_gateway.pickGalleryImage);
  }

  Future<void> loadDroppedPath(String path) => _load(path);

  void selectFilter(DeveloperLabFilter filter) {
    state = state.copyWith(selectedFilter: filter);
  }

  void setShowEdges(bool value) {
    state = state.copyWith(showEdges: value);
  }

  void setShowMask(bool value) {
    state = state.copyWith(showMask: value);
  }

  void updateGeometry(DeveloperGeometryControls controls) {
    state = state.copyWith(geometryControls: controls, clearFailure: true);
    if (!state.hasSource) return;
    _geometryDebounce?.cancel();
    _geometryDebounce = Timer(
      const Duration(milliseconds: 180),
      () => unawaited(_processGeometry()),
    );
  }

  void updateEnhancement(
    DeveloperEnhancementControls controls,
    DeveloperLabFilter affectedFilter,
  ) {
    state = state.copyWith(enhancementControls: controls, clearFailure: true);
    if (!state.hasSource) return;
    final timer = Timer(
      const Duration(milliseconds: 180),
      () => unawaited(_renderFilter(affectedFilter)),
    );
    if (affectedFilter == DeveloperLabFilter.magicColor) {
      _magicDebounce?.cancel();
      _magicDebounce = timer;
    } else {
      _ultraDebounce?.cancel();
      _ultraDebounce = timer;
    }
  }

  Future<void> runOcr() async {
    final source = state.source;
    if (source == null) return;
    final generation = _generation;
    state = state.copyWith(
      status: DeveloperScannerLabStatus.processing,
      clearFailure: true,
    );
    try {
      final result = await _gateway.runOcr(source.path);
      if (generation != _generation) return;
      state = state.copyWith(
        status: DeveloperScannerLabStatus.ready,
        ocrText: result.text,
        ocrConfidence: result.confidence,
        ocrLanguages: result.languages,
        ocrTimeMs: result.processingTimeMs,
      );
    } on Object {
      _failure('OCR could not complete for this image.');
    }
  }

  Future<void> exportDebugBundle() async {
    if (!state.hasSource || state.filterPreviews.isEmpty) return;
    if (state.ocrText == null) {
      await runOcr();
      if (state.ocrText == null) return;
    }
    final generation = _generation;
    state = state.copyWith(
      status: DeveloperScannerLabStatus.processing,
      clearFailure: true,
    );
    try {
      final directory = await _gateway.exportDebugBundle(state);
      if (generation != _generation) return;
      state = state.copyWith(
        status: DeveloperScannerLabStatus.ready,
        exportDirectory: directory,
      );
    } on Object {
      _failure('The Scanner Debug Bundle could not be written.');
    }
  }

  Future<void> _pickAndLoad(Future<String?> Function() picker) async {
    try {
      final path = await picker();
      if (path != null) await _load(path);
    } on Object {
      _failure('The selected image could not be opened.');
    }
  }

  Future<void> _load(String path) async {
    _cancelPendingWork();
    final generation = ++_generation;
    state = DeveloperScannerLabState.initial().copyWith(
      status: DeveloperScannerLabStatus.loading,
    );
    try {
      final source = await _gateway.loadSource(path);
      if (generation != _generation) return;
      state = state.copyWith(
        status: DeveloperScannerLabStatus.processing,
        source: source,
        filterPreviews: <DeveloperLabFilter, Uint8List>{
          DeveloperLabFilter.original: source.previewBytes,
        },
        clearGeometry: true,
        clearOcr: true,
        clearExport: true,
        clearFailure: true,
      );
      await _processGeometry(generation: generation);
      for (final filter in DeveloperLabFilter.values) {
        if (filter == DeveloperLabFilter.original) continue;
        await _renderFilter(filter, generation: generation);
      }
      if (generation == _generation) {
        state = state.copyWith(status: DeveloperScannerLabStatus.ready);
      }
    } on Object {
      if (generation == _generation) {
        _failure('Scanner Lab could not process this image.');
      }
    }
  }

  Future<void> _processGeometry({int? generation}) async {
    if (!state.hasSource) return;
    final request = generation ?? _generation;
    state = state.copyWith(
      status: DeveloperScannerLabStatus.processing,
      clearFailure: true,
    );
    try {
      final result = await _gateway.analyzeGeometry(state.geometryControls);
      if (request != _generation) return;
      state = state.copyWith(
        status: DeveloperScannerLabStatus.ready,
        corners: result.corners,
        confidence: result.confidence,
        confidences: result.confidences,
        detectionTimeMs: result.detectionTimeMs,
        edgeBytes: result.edgeBytes,
        maskBytes: result.maskBytes,
        perspectiveBytes: result.perspectiveBytes,
        illuminationBytes: result.illuminationBytes,
        candidateContoursBytes: result.candidateContoursBytes,
        winningPolygonBytes: result.winningPolygonBytes,
        candidates: result.candidates,
        clearCorners: result.corners == null,
        clearPerspective: result.perspectiveBytes == null,
      );
    } on Object {
      if (request == _generation) {
        _failure('Document geometry processing failed.');
      }
    }
  }

  Future<void> _renderFilter(
    DeveloperLabFilter filter, {
    int? generation,
  }) async {
    if (!state.hasSource || filter == DeveloperLabFilter.original) return;
    final request = generation ?? _generation;
    state = state.copyWith(
      status: DeveloperScannerLabStatus.processing,
      clearFailure: true,
    );
    try {
      final parameters = state.enhancementControls.parametersFor(filter);
      final result = await _gateway.enhance(filter, parameters);
      if (request != _generation) return;
      state = state.copyWith(
        status: DeveloperScannerLabStatus.ready,
        filterPreviews: <DeveloperLabFilter, Uint8List>{
          ...state.filterPreviews,
          filter: result.bytes,
        },
        enhancementTimesMs: <DeveloperLabFilter, double>{
          ...state.enhancementTimesMs,
          filter: result.processingTimeMs,
        },
        ocrInputBytes: result.ocrInputBytes,
      );
    } on Object {
      if (request == _generation) {
        _failure('${filter.label} processing failed.');
      }
    }
  }

  void _failure(String message) {
    state = state.copyWith(
      status: DeveloperScannerLabStatus.failure,
      failure: message,
    );
  }

  void _cancelPendingWork() {
    _geometryDebounce?.cancel();
    _magicDebounce?.cancel();
    _ultraDebounce?.cancel();
  }
}
