import 'dart:math';

import 'package:patram/features/smart_id/domain/entities/smart_id_document.dart';
import 'package:patram/features/smart_id/domain/entities/smart_id_failure.dart';
import 'package:patram/features/smart_id/domain/entities/smart_id_layout.dart';
import 'package:patram/features/smart_id/domain/repositories/smart_id_composition_repository.dart';

/// Plans aligned physical rectangles without decoding sensitive images.
final class PlanSmartIdLayout {
  /// Creates the pure layout planner.
  const PlanSmartIdLayout();

  /// Creates an A4 plan for the currently captured sides.
  SmartIdLayoutPlan call(SmartIdSession session) {
    if (!session.canCompose) {
      throw const SmartIdFailure(
        kind: SmartIdFailureKind.missingFront,
        code: 'smart_id_front_missing',
      );
    }
    final specification = session.specification;
    final desiredWidth = specification.widthFor(session.orientation);
    final desiredHeight = specification.heightFor(session.orientation);
    final availableWidth =
        SmartIdA4Page.widthMillimeters - (session.marginMillimeters * 2);
    final availableHeight =
        SmartIdA4Page.heightMillimeters - (session.marginMillimeters * 2);
    const gap = 12.0;
    final count = session.orderedCaptures.length;
    final requiredHeight = (desiredHeight * count) + (count > 1 ? gap : 0);
    final scale = min(
      1.0,
      min(availableWidth / desiredWidth, availableHeight / requiredHeight),
    );
    final width = desiredWidth * scale;
    final height = desiredHeight * scale;
    final scaledGap = gap * scale;
    final left = (SmartIdA4Page.widthMillimeters - width) / 2;
    final placements = session.orderedCaptures.indexed
        .map((entry) {
          final (index, capture) = entry;
          return SmartIdPlacement(
            side: capture.side,
            leftMillimeters: left,
            topMillimeters:
                session.marginMillimeters + (index * (height + scaledGap)),
            widthMillimeters: width,
            heightMillimeters: height,
          );
        })
        .toList(growable: false);
    return SmartIdLayoutPlan(
      marginMillimeters: session.marginMillimeters,
      placements: placements,
    );
  }
}

/// Generates one non-destructive A4 derivative from approved sides.
final class ComposeSmartId {
  /// Creates the use case.
  const ComposeSmartId(this._repository, this._planner, this._createId);

  final SmartIdCompositionRepository _repository;
  final PlanSmartIdLayout _planner;
  final String Function() _createId;

  /// Composes the current front and optional back.
  Future<SmartIdComposition> call(SmartIdSession session) {
    final layout = _planner(session);
    final images = session.orderedCaptures
        .map(
          (capture) => SmartIdCompositionImage(
            side: capture.side,
            image: capture.page.currentPreviewImage,
            quarterTurns: capture.page.rotationMetadata.quarterTurns,
          ),
        )
        .toList(growable: false);
    return _repository.compose(
      SmartIdCompositionRequest(
        compositionId: _createId(),
        sessionId: session.sessionId,
        layout: layout,
        images: images,
      ),
    );
  }
}
