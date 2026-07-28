import 'package:patram/features/document_session/domain/entities/session_image.dart';
import 'package:patram/features/smart_id/domain/entities/smart_id_document.dart';

/// A4 page size in physical millimetres.
abstract final class SmartIdA4Page {
  /// ISO A4 width.
  static const widthMillimeters = 210.0;

  /// ISO A4 height.
  static const heightMillimeters = 297.0;

  /// Print-ready raster width at 300 DPI.
  static const pixelWidth = 2480;

  /// Print-ready raster height at 300 DPI.
  static const pixelHeight = 3508;
}

/// One aligned identity-card side on the A4 canvas.
final class SmartIdPlacement {
  /// Creates a physical placement rectangle.
  const SmartIdPlacement({
    required this.side,
    required this.leftMillimeters,
    required this.topMillimeters,
    required this.widthMillimeters,
    required this.heightMillimeters,
  }) : assert(leftMillimeters >= 0),
       assert(topMillimeters >= 0),
       assert(widthMillimeters > 0),
       assert(heightMillimeters > 0);

  /// Front or back side represented by this rectangle.
  final SmartIdSide side;

  /// Distance from the A4 left edge.
  final double leftMillimeters;

  /// Distance from the A4 top edge.
  final double topMillimeters;

  /// Correct-ratio printed width.
  final double widthMillimeters;

  /// Correct-ratio printed height.
  final double heightMillimeters;
}

/// Deterministic layout plan created before any pixels are decoded.
final class SmartIdLayoutPlan {
  /// Creates an immutable A4 layout plan.
  SmartIdLayoutPlan({
    required this.marginMillimeters,
    required List<SmartIdPlacement> placements,
  }) : placements = List.unmodifiable(placements);

  /// Minimum user-selected A4 boundary margin.
  final double marginMillimeters;

  /// Front-then-back placements.
  final List<SmartIdPlacement> placements;
}

/// One immutable image input to the composition stage.
final class SmartIdCompositionImage {
  /// Creates a composition input.
  const SmartIdCompositionImage({
    required this.side,
    required this.image,
    required this.quarterTurns,
  }) : assert(quarterTurns >= 0 && quarterTurns < 4);

  /// Side represented by the image.
  final SmartIdSide side;

  /// Approved crop or enhancement derivative.
  final SessionImageReference image;

  /// Reversible display rotation applied during composition only.
  final int quarterTurns;
}

/// Complete immutable request for one A4 composition attempt.
final class SmartIdCompositionRequest {
  /// Creates a validated request.
  SmartIdCompositionRequest({
    required this.compositionId,
    required this.sessionId,
    required this.layout,
    required List<SmartIdCompositionImage> images,
  }) : assert(images.isNotEmpty),
       assert(images.length == layout.placements.length),
       assert(images.first.side == SmartIdSide.front),
       images = List.unmodifiable(images);

  /// Unique feature-owned derivative identity.
  final String compositionId;

  /// Source Smart ID draft identity.
  final String sessionId;

  /// Pixel-independent A4 plan.
  final SmartIdLayoutPlan layout;

  /// Approved images in front-then-back order.
  final List<SmartIdCompositionImage> images;
}

/// Generated A4 derivative ready for preview and PDF handoff.
final class SmartIdComposition {
  /// Creates composition metadata.
  const SmartIdComposition({
    required this.compositionId,
    required this.sessionId,
    required this.image,
    required this.layout,
    required this.createdAt,
  });

  /// Unique derivative identity.
  final String compositionId;

  /// Source draft identity.
  final String sessionId;

  /// Feature-owned A4 image.
  final SessionImageReference image;

  /// Placement metadata stored separately from source images.
  final SmartIdLayoutPlan layout;

  /// UTC completion time.
  final DateTime createdAt;
}
