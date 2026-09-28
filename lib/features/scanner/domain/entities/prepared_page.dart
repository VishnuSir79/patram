import 'package:patram/features/scanner/domain/entities/captured_page.dart';
import 'package:patram/features/scanner/domain/entities/document_detection.dart';
import 'package:patram/features/scanner/domain/entities/document_geometry.dart';

/// A perspective-corrected page ready for later review and OCR.
final class PreparedPage {
  /// Creates a flattened page reference.
  const PreparedPage({
    required this.uri,
    required this.source,
    required this.createdAt,
    required this.imageSize,
    this.originalUri,
    this.originalImageSize,
    this.cropCorners,
    this.cropQuarterTurns = 0,
  });

  /// App-private URI containing the flattened image.
  final Uri uri;

  /// Original ingress source.
  final CapturedPageSource source;

  /// UTC time at which the flattened asset was produced.
  final DateTime createdAt;

  /// Flattened image dimensions.
  final DocumentImageSize imageSize;

  /// Untouched source retained when this page is approved for a session.
  final Uri? originalUri;

  /// Oriented dimensions of [originalUri].
  final DocumentImageSize? originalImageSize;

  /// Approved crop coordinates associated with this derivative.
  final DocumentCorners? cropCorners;

  /// Rotation applied to the source before perspective correction.
  final int cropQuarterTurns;

  /// Whether this page is safe to hand to a reversible document session.
  bool get hasOriginalProvenance {
    return originalUri != null &&
        originalImageSize != null &&
        cropCorners != null &&
        cropQuarterTurns >= 0 &&
        cropQuarterTurns < 4;
  }

  /// Attaches immutable source and crop provenance to a crop derivative.
  PreparedPage withSourceProvenance({
    required Uri originalUri,
    required DocumentImageSize originalImageSize,
    required DocumentCorners cropCorners,
    required int cropQuarterTurns,
  }) {
    return PreparedPage(
      uri: uri,
      source: source,
      createdAt: createdAt,
      imageSize: imageSize,
      originalUri: originalUri,
      originalImageSize: originalImageSize,
      cropCorners: cropCorners,
      cropQuarterTurns: cropQuarterTurns,
    );
  }
}

/// Review state that retains the original until the crop is confirmed.
final class CropReviewDraft {
  /// Creates a reviewable crop proposal.
  const CropReviewDraft({
    required this.original,
    required this.analysis,
    required this.corners,
    required this.automaticCrop,
    required this.quarterTurns,
    required this.wasManuallyAdjusted,
  });

  /// Original high-resolution page retained during review.
  final CapturedPage original;

  /// High-resolution detection and bounded preview.
  final DetectedDocument analysis;

  /// Current user-visible crop corners in oriented image coordinates.
  final DocumentCorners corners;

  /// Automatic crop derivative, or the retained source until confirmation.
  final PreparedPage automaticCrop;

  /// Clockwise rotation applied during review.
  final int quarterTurns;

  /// Whether the automatic crop has been changed by the user.
  final bool wasManuallyAdjusted;

  /// Current oriented image dimensions.
  DocumentImageSize get orientedImageSize {
    return quarterTurns.isOdd ? analysis.imageSize.rotated : analysis.imageSize;
  }

  /// Whether Continue can safely produce a page.
  bool get canConfirm => corners.isValid;

  /// Updates one manually controlled corner.
  CropReviewDraft updateCorner(DocumentCorner corner, NormalizedPoint point) {
    return copyWith(
      corners: corners.replace(corner, point),
      wasManuallyAdjusted: true,
    );
  }

  /// Rotates the preview and its corner coordinates clockwise.
  CropReviewDraft rotateClockwise() {
    return copyWith(
      corners: corners.rotateClockwise(),
      quarterTurns: (quarterTurns + 1) % 4,
      wasManuallyAdjusted: true,
    );
  }

  /// Returns a copy with review values updated.
  CropReviewDraft copyWith({
    DocumentCorners? corners,
    int? quarterTurns,
    bool? wasManuallyAdjusted,
  }) {
    return CropReviewDraft(
      original: original,
      analysis: analysis,
      corners: corners ?? this.corners,
      automaticCrop: automaticCrop,
      quarterTurns: quarterTurns ?? this.quarterTurns,
      wasManuallyAdjusted: wasManuallyAdjusted ?? this.wasManuallyAdjusted,
    );
  }
}

/// Ordered page collection for one active scan session.
final class ScanBatch {
  /// Free-tier page maximum.
  static const freeMaximumPages = 25;

  /// Practical integer sentinel representing no commercial page limit.
  static const unlimitedMaximumPages = 0x7fffffff;

  /// Backward-compatible name for the Free default.
  static const absoluteMaximumPages = freeMaximumPages;

  /// Creates an immutable batch.
  ScanBatch({
    List<PreparedPage> pages = const [],
    this.maximumPages = absoluteMaximumPages,
  }) : assert(maximumPages > 0 && maximumPages <= unlimitedMaximumPages),
       assert(pages.length <= maximumPages),
       pages = List.unmodifiable(pages);

  /// Creates an empty scan batch without allocating a mutable list.
  const ScanBatch.empty({this.maximumPages = absoluteMaximumPages})
    : assert(maximumPages > 0 && maximumPages <= unlimitedMaximumPages),
      pages = const [];

  /// Flattened pages in capture order.
  final List<PreparedPage> pages;

  /// Page limit for this scanner entry, never greater than the MVP maximum.
  final int maximumPages;

  /// Whether another page can be added.
  bool get canAddPage => pages.length < maximumPages;

  /// Adds one page at the end of capture order.
  ScanBatch add(PreparedPage page) {
    if (!canAddPage) {
      throw StateError('The scan batch is full.');
    }
    return ScanBatch(pages: [...pages, page], maximumPages: maximumPages);
  }
}
