import 'package:flutter_test/flutter_test.dart';
import 'package:patram/features/document_session/domain/entities/session_image.dart';
import 'package:patram/features/document_session/domain/entities/session_page.dart';
import 'package:patram/features/smart_id/domain/entities/smart_id_document.dart';
import 'package:patram/features/smart_id/domain/entities/smart_id_layout.dart';
import 'package:patram/features/smart_id/domain/usecases/compose_smart_id.dart';

void main() {
  test('declares every supported ID type in stable display order', () {
    expect(
      SmartIdSpecification.specifications.map((value) => value.type),
      SmartIdType.values,
    );
    expect(SmartIdSpecification.forType(SmartIdType.pan).supportsBack, isFalse);
    expect(
      SmartIdSpecification.forType(SmartIdType.passport).supportsBack,
      isFalse,
    );
    expect(
      SmartIdSpecification.forType(SmartIdType.aadhaar).supportsBack,
      isTrue,
    );
  });

  test('aligns front and back without changing the configured ratio', () {
    final session = _session(
      type: SmartIdType.aadhaar,
      orientation: SmartIdOrientation.landscape,
      back: _capture(SmartIdSide.back, 'back'),
    );

    final plan = const PlanSmartIdLayout()(session);

    expect(plan.placements, hasLength(2));
    final front = plan.placements.first;
    final back = plan.placements.last;
    expect(front.side, SmartIdSide.front);
    expect(back.side, SmartIdSide.back);
    expect(front.leftMillimeters, back.leftMillimeters);
    expect(front.widthMillimeters, back.widthMillimeters);
    expect(front.heightMillimeters, back.heightMillimeters);
    expect(front.topMillimeters, session.marginMillimeters);
    expect(back.topMillimeters, greaterThan(front.topMillimeters));
    expect(
      front.widthMillimeters / front.heightMillimeters,
      closeTo(session.specification.aspectRatioFor(session.orientation), 0.001),
    );
    expect(
      back.topMillimeters + back.heightMillimeters,
      lessThanOrEqualTo(
        SmartIdA4Page.heightMillimeters - session.marginMillimeters,
      ),
    );
  });

  test('portrait policy flips placement while preserving all content', () {
    final session = _session(
      type: SmartIdType.voterId,
      orientation: SmartIdOrientation.portrait,
    );

    final placement = const PlanSmartIdLayout()(session).placements.single;

    expect(
      placement.heightMillimeters,
      greaterThan(placement.widthMillimeters),
    );
    expect(
      placement.widthMillimeters / placement.heightMillimeters,
      closeTo(session.specification.aspectRatioFor(session.orientation), 0.001),
    );
  });
}

SmartIdSession _session({
  required SmartIdType type,
  required SmartIdOrientation orientation,
  SmartIdSideCapture? back,
}) {
  return SmartIdSession(
    sessionId: 'smart-1',
    createdAt: DateTime.utc(2026, 7, 20),
    specification: SmartIdSpecification.forType(type),
    orientation: orientation,
    marginMillimeters: 10,
    front: _capture(SmartIdSide.front, 'front'),
    back: back,
  );
}

SmartIdSideCapture _capture(SmartIdSide side, String id) {
  return SmartIdSideCapture(
    side: side,
    page: SessionPage(
      pageId: id,
      originalImage: SessionImageReference(
        uri: Uri.file('$id-original.jpg'),
        width: 1600,
        height: 1000,
      ),
      processedImage: SessionImageReference(
        uri: Uri.file('$id-crop.jpg'),
        width: 1586,
        height: 1000,
      ),
      cropMetadata: SessionCropMetadata(
        corners: const [
          SessionCropPoint(x: 0, y: 0),
          SessionCropPoint(x: 1, y: 0),
          SessionCropPoint(x: 1, y: 1),
          SessionCropPoint(x: 0, y: 1),
        ],
        sourceQuarterTurns: 0,
      ),
      enhancementMetadata: SessionEnhancementMetadata.original,
      rotationMetadata: SessionRotationMetadata.none,
    ),
  );
}
