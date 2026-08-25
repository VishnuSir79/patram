import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patram/features/developer_scanner_lab/data/developer_scanner_lab_gateway.dart';
import 'package:patram/features/developer_scanner_lab/domain/entities/developer_scanner_lab_models.dart';
import 'package:patram/features/developer_scanner_lab/presentation/providers/developer_scanner_lab_provider.dart';
import 'package:patram/features/developer_scanner_lab/presentation/providers/developer_scanner_lab_state.dart';
import 'package:patram/features/document_session/domain/entities/session_image.dart';

void main() {
  test('runtime controls rerun only their affected processing stage', () async {
    final gateway = _FakeDeveloperScannerLabGateway();
    final container = ProviderContainer(
      overrides: [
        developerScannerLabGatewayProvider.overrideWithValue(gateway),
      ],
    );
    addTearDown(container.dispose);
    final subscription = container.listen(
      developerScannerLabControllerProvider,
      (_, _) {},
      fireImmediately: true,
    );
    addTearDown(subscription.close);
    final controller = container.read(
      developerScannerLabControllerProvider.notifier,
    );

    await controller.loadDroppedPath('document.jpg');

    expect(gateway.geometryRuns, 1);
    expect(gateway.enhancedFilters.length, 6);

    final initialControls = container
        .read(developerScannerLabControllerProvider)
        .enhancementControls;
    controller.updateEnhancement(
      initialControls.copyWith(magicPaperWhiten: 0.4),
      DeveloperLabFilter.magicColor,
    );
    await Future<void>.delayed(const Duration(milliseconds: 240));

    expect(
      gateway.enhancedFilters
          .where((filter) => filter == DeveloperLabFilter.magicColor)
          .length,
      2,
    );
    expect(
      gateway.enhancedFilters
          .where((filter) => filter == DeveloperLabFilter.ultra)
          .length,
      1,
    );

    final geometry = container
        .read(developerScannerLabControllerProvider)
        .geometryControls;
    controller.updateGeometry(geometry.copyWith(edgeThreshold: 0.8));
    await Future<void>.delayed(const Duration(milliseconds: 240));

    expect(gateway.geometryRuns, 2);
  });

  test('debug bundle export reuses stages and obtains OCR once', () async {
    final gateway = _FakeDeveloperScannerLabGateway();
    final container = ProviderContainer(
      overrides: [
        developerScannerLabGatewayProvider.overrideWithValue(gateway),
      ],
    );
    addTearDown(container.dispose);
    final subscription = container.listen(
      developerScannerLabControllerProvider,
      (_, _) {},
      fireImmediately: true,
    );
    addTearDown(subscription.close);
    final controller = container.read(
      developerScannerLabControllerProvider.notifier,
    );

    await controller.loadDroppedPath('document.jpg');
    final geometryRuns = gateway.geometryRuns;
    final enhancementRuns = gateway.enhancedFilters.length;
    await controller.exportDebugBundle();

    expect(gateway.ocrRuns, 1);
    expect(gateway.exportRuns, 1);
    expect(gateway.geometryRuns, geometryRuns);
    expect(gateway.enhancedFilters.length, enhancementRuns);
    expect(
      container.read(developerScannerLabControllerProvider).exportDirectory,
      '/storage/emulated/0/Download/PatramDebug/20260825-120000-000',
    );
  });
}

final class _FakeDeveloperScannerLabGateway
    implements DeveloperScannerLabGateway {
  final List<DeveloperLabFilter> enhancedFilters = <DeveloperLabFilter>[];
  var geometryRuns = 0;
  var ocrRuns = 0;
  var exportRuns = 0;

  @override
  Future<DeveloperGeometryResult> analyzeGeometry(
    DeveloperGeometryControls controls,
  ) async {
    geometryRuns += 1;
    return DeveloperGeometryResult(
      corners: null,
      confidence: 0,
      detectionTimeMs: 12,
      edgeBytes: Uint8List.fromList(<int>[1]),
      maskBytes: Uint8List.fromList(<int>[2]),
      perspectiveBytes: null,
      illuminationBytes: Uint8List.fromList(<int>[3]),
      candidateContoursBytes: Uint8List.fromList(<int>[4]),
      winningPolygonBytes: Uint8List.fromList(<int>[5]),
      candidates: const <DeveloperGeometryCandidateDiagnostic>[],
    );
  }

  @override
  Future<void> clear() async {}

  @override
  Future<DeveloperEnhancementResult> enhance(
    DeveloperLabFilter filter,
    SessionEnhancementParameters parameters,
  ) async {
    enhancedFilters.add(filter);
    return DeveloperEnhancementResult(
      bytes: Uint8List.fromList(<int>[filter.index]),
      processingTimeMs: 20,
    );
  }

  @override
  Future<String> exportDebugBundle(DeveloperScannerLabState state) async {
    exportRuns += 1;
    return '/storage/emulated/0/Download/PatramDebug/20260825-120000-000';
  }

  @override
  Future<DeveloperLabSource> loadSource(String path) async {
    return DeveloperLabSource(
      path: path,
      width: 1200,
      height: 1600,
      previewBytes: Uint8List.fromList(<int>[0]),
    );
  }

  @override
  Future<String?> pickCameraImage() async => null;

  @override
  Future<String?> pickGalleryImage() async => null;

  @override
  Future<DeveloperOcrResult> runOcr(String sourcePath) async {
    ocrRuns += 1;
    return const DeveloperOcrResult(
      text: 'Patram',
      confidence: 0.94,
      languages: <String>{'en'},
      processingTimeMs: 18,
    );
  }
}
