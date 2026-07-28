import 'dart:typed_data';

/// Data-boundary searchable text line.
final class PdfTextLineData {
  /// Creates a line transfer object.
  const PdfTextLineData({
    required this.text,
    required this.left,
    required this.top,
    required this.right,
    required this.bottom,
  });

  /// Searchable text.
  final String text;

  /// Optional normalized coordinates.
  final double? left;
  final double? top;
  final double? right;
  final double? bottom;
}

/// Data-boundary reviewed text projection.
final class PdfSearchTextData {
  /// Creates a reviewed text transfer object.
  PdfSearchTextData({
    required this.text,
    required this.hasExactLineMapping,
    required List<PdfTextLineData> lines,
  }) : lines = List.unmodifiable(lines);

  /// Final reviewed text.
  final String text;

  /// Whether line coordinates correspond exactly to [text].
  final bool hasExactLineMapping;

  /// Lines in logical order.
  final List<PdfTextLineData> lines;
}

/// Data-boundary page source.
final class PdfPageData {
  /// Creates a page transfer object.
  const PdfPageData({
    required this.path,
    required this.pageIndex,
    required this.rotationDegrees,
    required this.searchText,
  });

  /// App-private source file path.
  final String path;

  /// Zero-based approved order.
  final int pageIndex;

  /// Approved clockwise rotation.
  final int rotationDegrees;

  /// Optional final reviewed text.
  final PdfSearchTextData? searchText;
}

/// Complete worker-isolate request using data-only types.
final class PdfDataRequest {
  /// Creates a PDF data request.
  PdfDataRequest({
    required this.exportId,
    required this.fileName,
    required this.paperSize,
    required this.marginMillimeters,
    required this.compression,
    required this.searchable,
    required List<PdfPageData> pages,
    this.watermarkText,
  }) : pages = List.unmodifiable(pages);

  /// Attempt identity.
  final String exportId;

  /// Sanitized handoff filename.
  final String fileName;

  /// Stable paper-size identifier.
  final String paperSize;

  /// Equal physical margin.
  final double marginMillimeters;

  /// Stable compression identifier.
  final String compression;

  /// Whether to add reviewed invisible text.
  final bool searchable;

  /// Visible page watermark, or null when the entitlement removes it.
  final String? watermarkText;

  /// Ordered pages.
  final List<PdfPageData> pages;
}

/// Base data event from the worker isolate.
sealed class PdfDataEvent {
  const PdfDataEvent();
}

/// Page-bounded worker progress.
final class PdfDataProgress extends PdfDataEvent {
  /// Creates a progress event.
  const PdfDataProgress({
    required this.currentPageIndex,
    required this.completedPages,
    required this.totalPages,
    required this.progress,
  });

  final int currentPageIndex;
  final int completedPages;
  final int totalPages;
  final double progress;
}

/// Worker completion with transferred PDF memory.
final class PdfDataCompleted extends PdfDataEvent {
  /// Creates a completion event.
  const PdfDataCompleted(this.bytes);

  /// Owned PDF bytes materialized on the main isolate.
  final Uint8List bytes;
}

/// Stable data-boundary failure without content or file paths.
final class PdfDataException implements Exception {
  /// Creates a data exception.
  const PdfDataException(this.code);

  /// Privacy-safe diagnostic code.
  final String code;
}

/// Isolated background PDF generation boundary.
abstract interface class PdfDataSource {
  /// Generates a PDF and reports progress.
  Stream<PdfDataEvent> generate(PdfDataRequest request);

  /// Cancels a matching worker immediately.
  Future<void> cancel(String exportId);
}

/// Platform share/print data boundary.
abstract interface class PdfHandoffDataSource {
  /// Opens the system Sharesheet.
  Future<bool> share(Uint8List bytes, String fileName);

  /// Opens the system print UI.
  Future<bool> print(Uint8List bytes, String fileName, String paperSize);
}
