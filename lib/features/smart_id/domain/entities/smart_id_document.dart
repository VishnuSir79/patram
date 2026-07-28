import 'package:patram/features/document_session/domain/entities/session_page.dart';

/// Government-issued identity document types supported by Smart ID mode.
enum SmartIdType {
  aadhaar,
  pan,
  drivingLicence,
  passport,
  voterId,
  janAadhaar,
  vehicleRc,
}

/// Physical orientation used by the print layout.
enum SmartIdOrientation { landscape, portrait }

/// Independently captured identity-document sides.
enum SmartIdSide { front, back }

/// Stable layout policy for one supported identity document.
final class SmartIdSpecification {
  /// Creates an immutable identity-document specification.
  const SmartIdSpecification({
    required this.type,
    required this.label,
    required this.landscapeWidthMillimeters,
    required this.landscapeHeightMillimeters,
    required this.defaultOrientation,
    required this.supportsBack,
  }) : assert(landscapeWidthMillimeters > landscapeHeightMillimeters),
       assert(landscapeHeightMillimeters > 0);

  /// Supported document type.
  final SmartIdType type;

  /// Localized-ready user-facing label.
  final String label;

  /// Long physical edge used to preserve the card ratio in print layout.
  final double landscapeWidthMillimeters;

  /// Short physical edge used to preserve the card ratio in print layout.
  final double landscapeHeightMillimeters;

  /// Recommended initial orientation, which remains user-controlled.
  final SmartIdOrientation defaultOrientation;

  /// Whether the document may include a separately scanned reverse side.
  final bool supportsBack;

  /// Width-to-height ratio for [orientation].
  double aspectRatioFor(SmartIdOrientation orientation) {
    return switch (orientation) {
      SmartIdOrientation.landscape =>
        landscapeWidthMillimeters / landscapeHeightMillimeters,
      SmartIdOrientation.portrait =>
        landscapeHeightMillimeters / landscapeWidthMillimeters,
    };
  }

  /// Physical layout width for [orientation].
  double widthFor(SmartIdOrientation orientation) {
    return orientation == SmartIdOrientation.landscape
        ? landscapeWidthMillimeters
        : landscapeHeightMillimeters;
  }

  /// Physical layout height for [orientation].
  double heightFor(SmartIdOrientation orientation) {
    return orientation == SmartIdOrientation.landscape
        ? landscapeHeightMillimeters
        : landscapeWidthMillimeters;
  }

  /// Returns the reviewed specification for [type].
  static SmartIdSpecification forType(SmartIdType type) {
    return specifications.firstWhere((value) => value.type == type);
  }

  /// Supported policies in stable display order.
  static const specifications = <SmartIdSpecification>[
    SmartIdSpecification(
      type: SmartIdType.aadhaar,
      label: 'Aadhaar Card',
      landscapeWidthMillimeters: 85.6,
      landscapeHeightMillimeters: 53.98,
      defaultOrientation: SmartIdOrientation.landscape,
      supportsBack: true,
    ),
    SmartIdSpecification(
      type: SmartIdType.pan,
      label: 'PAN Card',
      landscapeWidthMillimeters: 85.6,
      landscapeHeightMillimeters: 53.98,
      defaultOrientation: SmartIdOrientation.landscape,
      supportsBack: false,
    ),
    SmartIdSpecification(
      type: SmartIdType.drivingLicence,
      label: 'Driving Licence',
      landscapeWidthMillimeters: 85.6,
      landscapeHeightMillimeters: 53.98,
      defaultOrientation: SmartIdOrientation.landscape,
      supportsBack: true,
    ),
    SmartIdSpecification(
      type: SmartIdType.passport,
      label: 'Passport',
      landscapeWidthMillimeters: 125,
      landscapeHeightMillimeters: 88,
      defaultOrientation: SmartIdOrientation.landscape,
      supportsBack: false,
    ),
    SmartIdSpecification(
      type: SmartIdType.voterId,
      label: 'Voter ID',
      landscapeWidthMillimeters: 85.6,
      landscapeHeightMillimeters: 53.98,
      defaultOrientation: SmartIdOrientation.portrait,
      supportsBack: true,
    ),
    SmartIdSpecification(
      type: SmartIdType.janAadhaar,
      label: 'Jan Aadhaar',
      landscapeWidthMillimeters: 85.6,
      landscapeHeightMillimeters: 53.98,
      defaultOrientation: SmartIdOrientation.landscape,
      supportsBack: true,
    ),
    SmartIdSpecification(
      type: SmartIdType.vehicleRc,
      label: 'Vehicle RC',
      landscapeWidthMillimeters: 85.6,
      landscapeHeightMillimeters: 53.98,
      defaultOrientation: SmartIdOrientation.landscape,
      supportsBack: true,
    ),
  ];
}

/// One independently retained side using Patram's non-destructive page model.
final class SmartIdSideCapture {
  /// Creates a side capture.
  const SmartIdSideCapture({required this.side, required this.page});

  /// Front or back identity.
  final SmartIdSide side;

  /// Original, crop, enhancement, and rotation stages for this side.
  final SessionPage page;

  /// Returns this side with a new page-stage snapshot.
  SmartIdSideCapture copyWith({SessionPage? page}) {
    return SmartIdSideCapture(side: side, page: page ?? this.page);
  }
}

/// Long-lived Smart ID draft independent from scanner and export state.
final class SmartIdSession {
  /// Creates a validated Smart ID draft.
  SmartIdSession({
    required this.sessionId,
    required this.createdAt,
    required this.specification,
    required this.orientation,
    required this.marginMillimeters,
    required this.front,
    required this.back,
  }) : assert(marginMillimeters >= 0 && marginMillimeters <= 30),
       assert(front == null || front.side == SmartIdSide.front),
       assert(back == null || back.side == SmartIdSide.back),
       assert(specification.supportsBack || back == null);

  /// Stable local draft identity.
  final String sessionId;

  /// UTC creation time.
  final DateTime createdAt;

  /// Selected document policy.
  final SmartIdSpecification specification;

  /// User-controlled layout orientation.
  final SmartIdOrientation orientation;

  /// Minimum whitespace from the A4 page boundary.
  final double marginMillimeters;

  /// Independently retained front capture.
  final SmartIdSideCapture? front;

  /// Independently retained optional back capture.
  final SmartIdSideCapture? back;

  /// Whether the draft can be composed into an A4 layout.
  bool get canCompose => front != null;

  /// Captured sides in deterministic front-then-back order.
  List<SmartIdSideCapture> get orderedCaptures => [?front, ?back];

  /// Returns the capture for [side].
  SmartIdSideCapture? captureFor(SmartIdSide side) {
    return side == SmartIdSide.front ? front : back;
  }

  /// Returns a validated updated draft.
  SmartIdSession copyWith({
    SmartIdOrientation? orientation,
    double? marginMillimeters,
    SmartIdSideCapture? front,
    bool clearFront = false,
    SmartIdSideCapture? back,
    bool clearBack = false,
  }) {
    return SmartIdSession(
      sessionId: sessionId,
      createdAt: createdAt,
      specification: specification,
      orientation: orientation ?? this.orientation,
      marginMillimeters: marginMillimeters ?? this.marginMillimeters,
      front: clearFront ? null : front ?? this.front,
      back: clearBack ? null : back ?? this.back,
    );
  }
}
