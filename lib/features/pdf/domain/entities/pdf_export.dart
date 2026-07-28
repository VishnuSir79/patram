import 'dart:collection';
import 'dart:typed_data';

/// PDF page format options supported by the MVP export engine.
enum PdfPaperSize { a4, letter }

/// User-selected amount of image compression.
enum PdfCompressionPreset {
  /// Highest image fidelity and largest output.
  low,

  /// Balanced image fidelity and output size.
  medium,

  /// Smallest output with the strongest approved compression.
  high,
}

/// Whether the export contains only images or an invisible text layer.
enum PdfContentMode { imageOnly, searchable }

/// Immutable user-controlled PDF export settings.
final class PdfExportConfiguration {
  /// Creates validated export settings.
  const PdfExportConfiguration({
    required this.paperSize,
    required this.marginMillimeters,
    required this.compression,
    required this.contentMode,
    this.customWatermark,
  }) : assert(marginMillimeters >= 0 && marginMillimeters <= 30),
       assert(customWatermark == null || customWatermark.length <= 80);

  /// Physical paper size used for every page.
  final PdfPaperSize paperSize;

  /// Equal page margin in millimetres, from zero to thirty.
  final double marginMillimeters;

  /// Image recompression preset.
  final PdfCompressionPreset compression;

  /// Image-only or searchable output.
  final PdfContentMode contentMode;

  /// Optional Premium footer. Null or blank removes the watermark.
  final String? customWatermark;

  /// Balanced default suitable for common Indian documents.
  static const defaults = PdfExportConfiguration(
    paperSize: PdfPaperSize.a4,
    marginMillimeters: 10,
    compression: PdfCompressionPreset.medium,
    contentMode: PdfContentMode.searchable,
  );

  /// Returns a configuration with selected values replaced.
  PdfExportConfiguration copyWith({
    PdfPaperSize? paperSize,
    double? marginMillimeters,
    PdfCompressionPreset? compression,
    PdfContentMode? contentMode,
    String? customWatermark,
    bool clearCustomWatermark = false,
  }) {
    return PdfExportConfiguration(
      paperSize: paperSize ?? this.paperSize,
      marginMillimeters: marginMillimeters ?? this.marginMillimeters,
      compression: compression ?? this.compression,
      contentMode: contentMode ?? this.contentMode,
      customWatermark: clearCustomWatermark
          ? null
          : customWatermark ?? this.customWatermark,
    );
  }
}

/// Normalized searchable-text bounds independent of pixels and paper size.
final class PdfTextBounds {
  /// Creates a normalized rectangle.
  const PdfTextBounds({
    required this.left,
    required this.top,
    required this.right,
    required this.bottom,
  }) : assert(left >= 0 && left <= 1),
       assert(top >= 0 && top <= 1),
       assert(right >= 0 && right <= 1),
       assert(bottom >= 0 && bottom <= 1),
       assert(left <= right),
       assert(top <= bottom);

  /// Horizontal start from zero to one.
  final double left;

  /// Vertical start from zero to one.
  final double top;

  /// Horizontal end from zero to one.
  final double right;

  /// Vertical end from zero to one.
  final double bottom;
}

/// One searchable line retained in logical reading order.
final class PdfSearchTextLine {
  /// Creates a searchable line.
  const PdfSearchTextLine({required this.text, required this.bounds});

  /// Final reviewed line text.
  final String text;

  /// Source-relative position, when exact OCR mapping remains valid.
  final PdfTextBounds? bounds;
}

/// Final reviewed text supplied through the PDF text-source interface.
final class PdfSearchText {
  /// Creates immutable page text.
  PdfSearchText({
    required this.text,
    required this.hasExactLineMapping,
    required List<PdfSearchTextLine> lines,
  }) : lines = List.unmodifiable(lines);

  /// Final user-controlled text. An empty value is explicitly valid.
  final String text;

  /// Whether [lines] still correspond exactly to [text].
  final bool hasExactLineMapping;

  /// Lines in logical reading order.
  final List<PdfSearchTextLine> lines;
}

/// One approved image-stage output consumed by PDF generation.
final class PdfPageSource {
  /// Creates an immutable page source.
  const PdfPageSource({
    required this.pageId,
    required this.pageIndex,
    required this.imageUri,
    required this.pixelWidth,
    required this.pixelHeight,
    required this.rotationDegrees,
    required this.searchText,
  }) : assert(pageIndex >= 0),
       assert(pixelWidth > 0),
       assert(pixelHeight > 0),
       assert(
         rotationDegrees == 0 ||
             rotationDegrees == 90 ||
             rotationDegrees == 180 ||
             rotationDegrees == 270,
       );

  /// Stable source page identity.
  final String pageId;

  /// Zero-based approved page order.
  final int pageIndex;

  /// App-private approved image derivative.
  final Uri imageUri;

  /// Source pixel width before session rotation.
  final int pixelWidth;

  /// Source pixel height before session rotation.
  final int pixelHeight;

  /// Approved clockwise rotation.
  final int rotationDegrees;

  /// Optional reviewed OCR projection supplied through a repository boundary.
  final PdfSearchText? searchText;
}

/// Complete, ordered input to one PDF generation attempt.
final class PdfExportRequest {
  /// Creates and validates a PDF request.
  PdfExportRequest({
    required this.exportId,
    required this.sessionId,
    required this.fileName,
    required this.configuration,
    required List<PdfPageSource> pages,
    this.watermarkText,
  }) : assert(pages.isNotEmpty),
       assert(pages.indexed.every((entry) => entry.$1 == entry.$2.pageIndex)),
       assert(pages.map((page) => page.pageId).toSet().length == pages.length),
       assert(
         configuration.contentMode != PdfContentMode.searchable ||
             pages.every((page) => page.searchText != null),
       ),
       pages = List.unmodifiable(pages);

  /// Unique attempt identity used for cancellation and metadata.
  final String exportId;

  /// Stable source session identity.
  final String sessionId;

  /// Sanitized user-visible PDF filename.
  final String fileName;

  /// Export settings fixed for this attempt.
  final PdfExportConfiguration configuration;

  /// Approved pages in authoritative order.
  final List<PdfPageSource> pages;

  /// Visible footer applied to every page, or null for no watermark.
  final String? watermarkText;
}

/// Stable free-tier watermark copy used by every PDF export surface.
abstract final class PdfWatermarks {
  /// Bilingual wording required for Patram free exports.
  static const freeBilingual =
      'Scanned by Patram · पत्रम् द्वारा स्कैन किया गया';
}

/// Completed in-memory PDF content awaiting explicit system handoff.
final class PdfArtifact {
  /// Creates an owned PDF artifact.
  PdfArtifact(
    this._bytes, {
    required this.exportId,
    required this.fileName,
    required this.pageCount,
  }) : assert(pageCount > 0);

  /// Export attempt identity.
  final String exportId;

  /// Sanitized handoff filename.
  final String fileName;

  /// Number of pages in the generated document.
  final int pageCount;

  Uint8List _bytes;

  /// Read-only view of generated bytes.
  Uint8List get bytes => _bytes.asUnmodifiableView();

  /// Generated byte count.
  int get byteSize => _bytes.length;

  /// Whether content has been cleared after handoff or disposal.
  bool get isCleared => _bytes.isEmpty;

  /// Best-effort memory clearing after content is no longer needed.
  void clear() {
    _bytes.fillRange(0, _bytes.length, 0);
    _bytes = Uint8List(0);
  }
}

/// Lifecycle state retained separately from PDF content and source images.
enum PdfExportStatus {
  preparing,
  generating,
  completed,
  cancelled,
  failed,
  handedOff,
}

/// User-directed external handoff type.
enum PdfHandoffKind { share, print }

/// Non-content export metadata retained independently from generated bytes.
final class PdfExportMetadata {
  /// Creates export metadata.
  const PdfExportMetadata({
    required this.exportId,
    required this.sessionId,
    required this.createdAt,
    required this.updatedAt,
    required this.status,
    required this.configuration,
    required this.pageCount,
    required this.byteSize,
    required this.failureCode,
    required this.handoffKind,
  });

  /// Stable export attempt identity.
  final String exportId;

  /// Source session identity.
  final String sessionId;

  /// UTC attempt creation time.
  final DateTime createdAt;

  /// UTC time of the latest state transition.
  final DateTime updatedAt;

  /// Current export lifecycle.
  final PdfExportStatus status;

  /// Settings used by the attempt.
  final PdfExportConfiguration configuration;

  /// Approved source page count.
  final int pageCount;

  /// Generated byte size after completion, when available.
  final int? byteSize;

  /// Stable privacy-safe failure code, when present.
  final String? failureCode;

  /// Completed handoff type, when Patram's local handoff succeeded.
  final PdfHandoffKind? handoffKind;

  /// Returns metadata with one lifecycle transition applied.
  PdfExportMetadata copyWith({
    DateTime? updatedAt,
    PdfExportStatus? status,
    int? byteSize,
    bool clearByteSize = false,
    String? failureCode,
    bool clearFailure = false,
    PdfHandoffKind? handoffKind,
    bool clearHandoff = false,
  }) {
    return PdfExportMetadata(
      exportId: exportId,
      sessionId: sessionId,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      status: status ?? this.status,
      configuration: configuration,
      pageCount: pageCount,
      byteSize: clearByteSize ? null : byteSize ?? this.byteSize,
      failureCode: clearFailure ? null : failureCode ?? this.failureCode,
      handoffKind: clearHandoff ? null : handoffKind ?? this.handoffKind,
    );
  }
}

/// Base event emitted during background PDF generation.
sealed class PdfGenerationEvent {
  const PdfGenerationEvent();
}

/// Honest page-bounded generation progress.
final class PdfGenerationProgress extends PdfGenerationEvent {
  /// Creates a progress event.
  const PdfGenerationProgress({
    required this.currentPageIndex,
    required this.completedPages,
    required this.totalPages,
    required this.progress,
  }) : assert(currentPageIndex >= 0 && currentPageIndex < totalPages),
       assert(completedPages >= 0 && completedPages <= totalPages),
       assert(progress >= 0 && progress <= 1);

  /// Zero-based page currently being processed.
  final int currentPageIndex;

  /// Fully composed page count.
  final int completedPages;

  /// Total page count.
  final int totalPages;

  /// Overall progress from zero to one.
  final double progress;
}

/// Completed background generation event.
final class PdfGenerationCompleted extends PdfGenerationEvent {
  /// Creates a completion event.
  const PdfGenerationCompleted(this.artifact);

  /// Generated in-memory PDF.
  final PdfArtifact artifact;
}

/// Read-only view of export history entries.
typedef PdfExportHistory = UnmodifiableListView<PdfExportMetadata>;
