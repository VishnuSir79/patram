import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patram/features/document_session/domain/entities/session_image.dart';
import 'package:patram/features/document_session/domain/entities/session_page.dart';
import 'package:patram/features/scanner/domain/entities/captured_page.dart';
import 'package:patram/features/scanner/domain/entities/document_geometry.dart';
import 'package:patram/features/scanner/domain/entities/prepared_page.dart';
import 'package:patram/features/smart_id/data/repositories/memory_smart_id_session_repository.dart';
import 'package:patram/features/smart_id/domain/entities/smart_id_document.dart';
import 'package:patram/features/smart_id/domain/entities/smart_id_layout.dart';
import 'package:patram/features/smart_id/domain/repositories/smart_id_composition_repository.dart';
import 'package:patram/features/smart_id/domain/repositories/smart_id_processing_repository.dart';
import 'package:patram/features/smart_id/domain/repositories/smart_id_recovery_repository.dart';
import 'package:patram/features/smart_id/presentation/providers/smart_id_provider.dart';
import 'package:patram/features/smart_id/presentation/providers/smart_id_state.dart';

void main() {
  test('captures sides separately and composes approved order', () async {
    final processing = _FakeProcessingRepository();
    final composition = _FakeCompositionRepository();
    var id = 0;
    final container = ProviderContainer(
      overrides: [
        smartIdSessionRepositoryProvider.overrideWithValue(
          MemorySmartIdSessionRepository(),
        ),
        smartIdProcessingRepositoryProvider.overrideWithValue(processing),
        smartIdCompositionRepositoryProvider.overrideWithValue(composition),
        smartIdClockProvider.overrideWithValue(() => DateTime.utc(2026, 7, 20)),
        smartIdIdFactoryProvider.overrideWithValue(() => 'id-${id++}'),
      ],
    );
    addTearDown(container.dispose);
    final controller = container.read(smartIdControllerProvider.notifier);

    await controller.start(SmartIdType.aadhaar);
    expect(
      container.read(smartIdControllerProvider).phase,
      SmartIdPhase.awaitingFront,
    );
    expect(
      await controller.acceptPreparedSide(
        SmartIdSide.front,
        _prepared('front'),
      ),
      isTrue,
    );
    expect(
      await controller.acceptPreparedSide(SmartIdSide.back, _prepared('back')),
      isTrue,
    );
    var state = container.read(smartIdControllerProvider);
    expect(
      state.session?.front?.page.originalImage.uri.path,
      contains('front'),
    );
    expect(state.session?.back?.page.originalImage.uri.path, contains('back'));

    await controller.setMargin(20);
    await controller.setOrientation(SmartIdOrientation.portrait);
    expect(await controller.compose(), isTrue);

    state = container.read(smartIdControllerProvider);
    expect(state.phase, SmartIdPhase.compositionReady);
    expect(state.composition?.image.width, SmartIdA4Page.pixelWidth);
    expect(composition.lastRequest?.images.map((value) => value.side), [
      SmartIdSide.front,
      SmartIdSide.back,
    ]);
    expect(state.session?.marginMillimeters, 20);
    expect(state.session?.orientation, SmartIdOrientation.portrait);

    expect(
      await controller.acceptPreparedSide(
        SmartIdSide.front,
        _prepared('replacement'),
      ),
      isTrue,
    );
    expect(processing.released, hasLength(1));
    expect(composition.discarded, hasLength(1));
    expect(container.read(smartIdControllerProvider).composition, isNull);
  });

  test('rejects a back side for single-sided policies', () async {
    final container = ProviderContainer(
      overrides: [
        smartIdSessionRepositoryProvider.overrideWithValue(
          MemorySmartIdSessionRepository(),
        ),
        smartIdProcessingRepositoryProvider.overrideWithValue(
          _FakeProcessingRepository(),
        ),
        smartIdCompositionRepositoryProvider.overrideWithValue(
          _FakeCompositionRepository(),
        ),
        smartIdIdFactoryProvider.overrideWithValue(() => 'id'),
      ],
    );
    addTearDown(container.dispose);
    final controller = container.read(smartIdControllerProvider.notifier);
    await controller.start(SmartIdType.pan);

    expect(
      await controller.acceptPreparedSide(SmartIdSide.back, _prepared('back')),
      isFalse,
    );
    expect(
      container.read(smartIdControllerProvider).phase,
      SmartIdPhase.failed,
    );
  });

  test(
    'recrops and enhances without replacing the retained original',
    () async {
      final processing = _FakeProcessingRepository();
      var id = 0;
      final container = ProviderContainer(
        overrides: [
          smartIdSessionRepositoryProvider.overrideWithValue(
            MemorySmartIdSessionRepository(),
          ),
          smartIdProcessingRepositoryProvider.overrideWithValue(processing),
          smartIdCompositionRepositoryProvider.overrideWithValue(
            _FakeCompositionRepository(),
          ),
          smartIdIdFactoryProvider.overrideWithValue(() => 'id-${id++}'),
        ],
      );
      addTearDown(container.dispose);
      final controller = container.read(smartIdControllerProvider.notifier);
      await controller.start(SmartIdType.aadhaar);
      await controller.acceptPreparedSide(
        SmartIdSide.front,
        _prepared('front'),
      );
      final original = container
          .read(smartIdControllerProvider)
          .session!
          .front!
          .page
          .originalImage;

      expect(await controller.beginRecrop(SmartIdSide.front), isTrue);
      expect(
        container.read(smartIdControllerProvider).phase,
        SmartIdPhase.recropping,
      );
      controller.rotateRecropClockwise();
      expect(await controller.confirmRecrop(), isTrue);
      expect(processing.recrops, 1);

      await controller.previewFilter(SessionEnhancementFilter.color);
      expect(
        container.read(smartIdControllerProvider).enhancementPreviewBytes,
        isNotEmpty,
      );
      expect(await controller.applyEnhancement(), isTrue);
      expect(processing.enhancements, 1);
      expect(
        container
            .read(smartIdControllerProvider)
            .session!
            .front!
            .page
            .originalImage,
        original,
      );
    },
  );

  test('restores an interrupted Smart ID review after restart', () async {
    final prepared = _prepared('recovered-front');
    final page = SessionPage(
      pageId: 'front-page',
      originalImage: SessionImageReference(
        uri: prepared.originalUri!,
        width: prepared.originalImageSize!.width,
        height: prepared.originalImageSize!.height,
      ),
      processedImage: SessionImageReference(
        uri: prepared.uri,
        width: prepared.imageSize.width,
        height: prepared.imageSize.height,
      ),
      cropMetadata: SessionCropMetadata(
        corners: prepared.cropCorners!.points
            .map((point) => SessionCropPoint(x: point.x, y: point.y))
            .toList(),
        sourceQuarterTurns: prepared.cropQuarterTurns,
      ),
      enhancementMetadata: SessionEnhancementMetadata.original,
      rotationMetadata: SessionRotationMetadata.none,
    );
    final recovered = SmartIdSession(
      sessionId: 'recovered-smart-id',
      createdAt: DateTime.utc(2026, 7, 25),
      specification: SmartIdSpecification.forType(SmartIdType.aadhaar),
      orientation: SmartIdOrientation.landscape,
      marginMillimeters: 10,
      front: SmartIdSideCapture(side: SmartIdSide.front, page: page),
      back: null,
    );
    final sessions = MemorySmartIdSessionRepository();
    final container = ProviderContainer(
      overrides: [
        smartIdSessionRepositoryProvider.overrideWithValue(sessions),
        smartIdRecoveryRepositoryProvider.overrideWithValue(
          _RecoveryRepository(recovered),
        ),
        smartIdProcessingRepositoryProvider.overrideWithValue(
          _FakeProcessingRepository(),
        ),
        smartIdCompositionRepositoryProvider.overrideWithValue(
          _FakeCompositionRepository(),
        ),
      ],
    );
    addTearDown(container.dispose);
    container.read(smartIdControllerProvider);

    for (var attempt = 0; attempt < 20; attempt += 1) {
      if (container.read(smartIdControllerProvider).session != null) {
        break;
      }
      await Future<void>.delayed(Duration.zero);
    }

    final state = container.read(smartIdControllerProvider);
    expect(state.phase, SmartIdPhase.reviewing);
    expect(state.session?.sessionId, 'recovered-smart-id');
    expect(sessions.readActive()?.front?.page.pageId, 'front-page');
  });
}

final class _RecoveryRepository implements SmartIdRecoveryRepository {
  _RecoveryRepository(this.session);

  SmartIdSession? session;

  @override
  Future<void> clear() async {
    session = null;
  }

  @override
  Future<SmartIdSession?> read() async => session;

  @override
  Future<void> save(SmartIdSession session) async {
    this.session = session;
  }

  @override
  Future<SmartIdSession> secureImages(SmartIdSession session) async => session;
}

PreparedPage _prepared(String id) {
  return PreparedPage(
    uri: Uri.file('$id-crop.jpg'),
    source: CapturedPageSource.camera,
    createdAt: DateTime.utc(2026, 7, 20),
    imageSize: const DocumentImageSize(width: 1586, height: 1000),
    originalUri: Uri.file('$id-original.jpg'),
    originalImageSize: const DocumentImageSize(width: 1700, height: 1100),
    cropCorners: const DocumentCorners.fallback(),
    cropQuarterTurns: 0,
  );
}

final class _FakeProcessingRepository implements SmartIdProcessingRepository {
  final released = <SmartIdSideCapture>[];
  int recrops = 0;
  int enhancements = 0;

  @override
  Future<SmartIdSideCapture> applyEnhancement({
    required SmartIdSideCapture capture,
    required SessionEnhancementFilter filter,
  }) async {
    enhancements += 1;
    return capture;
  }

  @override
  Future<Uint8List> loadOriginalPreview(SmartIdSideCapture capture) async {
    return Uint8List.fromList([1, 2, 3]);
  }

  @override
  Future<SmartIdSideCapture> recrop({
    required SmartIdSideCapture capture,
    required DocumentCorners corners,
    required int quarterTurns,
  }) async {
    recrops += 1;
    return capture;
  }

  @override
  Future<void> releaseCapture(SmartIdSideCapture capture) async {
    released.add(capture);
  }

  @override
  Future<Uint8List> renderEnhancementPreview({
    required SmartIdSideCapture capture,
    required SessionEnhancementFilter filter,
  }) async {
    return Uint8List.fromList([4, 5, 6]);
  }
}

final class _FakeCompositionRepository implements SmartIdCompositionRepository {
  SmartIdCompositionRequest? lastRequest;
  final discarded = <SmartIdComposition>[];

  @override
  Future<SmartIdComposition> compose(SmartIdCompositionRequest request) async {
    lastRequest = request;
    return SmartIdComposition(
      compositionId: request.compositionId,
      sessionId: request.sessionId,
      image: SessionImageReference(
        uri: Uri.file('a4.jpg'),
        width: SmartIdA4Page.pixelWidth,
        height: SmartIdA4Page.pixelHeight,
      ),
      layout: request.layout,
      createdAt: DateTime.utc(2026, 7, 20),
    );
  }

  @override
  Future<void> discard(SmartIdComposition composition) async {
    discarded.add(composition);
  }
}
