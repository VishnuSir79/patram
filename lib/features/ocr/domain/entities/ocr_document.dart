import 'dart:collection';

/// OCR script model selected for a page.
enum OcrScript { latin, devanagari }

/// A normalized text-region rectangle independent of source resolution.
final class OcrBoundingBox {
  /// Creates a normalized rectangle.
  const OcrBoundingBox({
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

/// One recognized line with optional engine-provided metadata.
final class OcrTextLine {
  /// Creates an immutable recognized line.
  const OcrTextLine({
    required this.text,
    required this.boundingBox,
    this.confidence,
    this.languageTag,
  }) : assert(confidence == null || (confidence >= 0 && confidence <= 1));

  /// Text in reading order.
  final String text;

  /// Location in the correctly oriented OCR input.
  final OcrBoundingBox? boundingBox;

  /// Recognizer confidence from zero to one, when provided.
  final double? confidence;

  /// BCP-47 language tag reported by the recognizer, when known.
  final String? languageTag;
}

/// Page input passed across the OCR engine boundary.
final class OcrPageInput {
  /// Creates a page recognition request.
  const OcrPageInput({
    required this.requestId,
    required this.pageId,
    required this.pageIndex,
    required this.imageUri,
    required this.rotationDegrees,
  }) : assert(pageIndex >= 0),
       assert(
         rotationDegrees == 0 ||
             rotationDegrees == 90 ||
             rotationDegrees == 180 ||
             rotationDegrees == 270,
       );

  /// Unique identity for cancellation of this attempt.
  final String requestId;

  /// Stable page identity.
  final String pageId;

  /// Zero-based position in the approved document order.
  final int pageIndex;

  /// App-private image from the latest approved image stage.
  final Uri imageUri;

  /// Clockwise session rotation applied before recognition.
  final int rotationDegrees;
}

/// Engine output before document identity and edit state are attached.
final class OcrRecognition {
  /// Creates an immutable recognition result.
  OcrRecognition({
    required this.text,
    required List<OcrTextLine> lines,
    required Set<String> detectedLanguages,
    required this.script,
    required this.confidence,
    required this.engineVersion,
  }) : assert(confidence == null || (confidence >= 0 && confidence <= 1)),
       lines = List.unmodifiable(lines),
       detectedLanguages = Set.unmodifiable(detectedLanguages);

  /// Full recognized text in engine reading order.
  final String text;

  /// Recognized line metadata in reading order.
  final List<OcrTextLine> lines;

  /// BCP-47 language tags detected on this page.
  final Set<String> detectedLanguages;

  /// Script model selected for the final output.
  final OcrScript script;

  /// Mean line confidence, when the engine provides confidence values.
  final double? confidence;

  /// Stable engine and model version used for this result.
  final String engineVersion;
}

/// OCR output and editable text for one page, stored separately from images.
final class OcrPageText {
  /// Creates immutable page text.
  OcrPageText({
    required this.pageId,
    required this.pageIndex,
    required this.sourceText,
    required this.editableText,
    required List<OcrTextLine> lines,
    required Set<String> detectedLanguages,
    required this.script,
    required this.confidence,
    required this.engineVersion,
    required this.recognizedAt,
  }) : assert(pageIndex >= 0),
       assert(confidence == null || (confidence >= 0 && confidence <= 1)),
       lines = List.unmodifiable(lines),
       detectedLanguages = Set.unmodifiable(detectedLanguages);

  /// Stable page identity shared with the scan session.
  final String pageId;

  /// Zero-based approved page order.
  final int pageIndex;

  /// Untouched engine output retained for reset and provenance.
  final String sourceText;

  /// User-controlled copy, initially equal to [sourceText].
  final String editableText;

  /// Source line metadata retained independently from edits.
  final List<OcrTextLine> lines;

  /// Languages detected in the engine output.
  final Set<String> detectedLanguages;

  /// Script model selected for this page.
  final OcrScript script;

  /// Mean page confidence, when available.
  final double? confidence;

  /// Recognizer/model version used for provenance.
  final String engineVersion;

  /// UTC completion time for the latest recognition attempt.
  final DateTime recognizedAt;

  /// Whether the user-controlled text differs from the source OCR output.
  bool get isEdited => editableText != sourceText;

  /// Returns a non-destructive text edit while retaining OCR provenance.
  OcrPageText withEditableText(String value) {
    return OcrPageText(
      pageId: pageId,
      pageIndex: pageIndex,
      sourceText: sourceText,
      editableText: value,
      lines: lines,
      detectedLanguages: detectedLanguages,
      script: script,
      confidence: confidence,
      engineVersion: engineVersion,
      recognizedAt: recognizedAt,
    );
  }

  /// Restores editable text to the untouched recognizer output.
  OcrPageText restoreSourceText() => withEditableText(sourceText);
}

/// Page-ordered OCR document retained independently from the image session.
final class OcrDocument {
  /// Creates an OCR document with validated page identities and order.
  OcrDocument({
    required this.sessionId,
    required this.sessionCreatedAt,
    required List<String> pageOrder,
    required Map<String, OcrPageText> pages,
  }) : assert(pageOrder.toSet().length == pageOrder.length),
       assert(pages.keys.every(pageOrder.contains)),
       assert(
         pages.entries.every(
           (entry) =>
               entry.value.pageId == entry.key &&
               entry.value.pageIndex == pageOrder.indexOf(entry.key),
         ),
       ),
       pageOrder = List.unmodifiable(pageOrder),
       pages = UnmodifiableMapView(Map.of(pages));

  /// Stable source session identity.
  final String sessionId;

  /// Creation time of the image session used for provenance.
  final DateTime sessionCreatedAt;

  /// Stable page identities in the user-approved order.
  final List<String> pageOrder;

  /// Page results keyed by stable page identity.
  final Map<String, OcrPageText> pages;

  /// Successful page results in approved order.
  List<OcrPageText> get orderedPages {
    return pageOrder
        .map((pageId) => pages[pageId])
        .whereType<OcrPageText>()
        .toList(growable: false);
  }

  /// Whether every approved page has a stored OCR result.
  bool get isComplete => pages.length == pageOrder.length;

  /// Stores or replaces one page result without changing document order.
  OcrDocument withPage(OcrPageText page) {
    final expectedIndex = pageOrder.indexOf(page.pageId);
    if (expectedIndex < 0 || expectedIndex != page.pageIndex) {
      throw ArgumentError.value(page.pageId, 'page', 'Page is not in order.');
    }
    return OcrDocument(
      sessionId: sessionId,
      sessionCreatedAt: sessionCreatedAt,
      pageOrder: pageOrder,
      pages: {...pages, page.pageId: page},
    );
  }

  /// Updates user-controlled text without changing source OCR metadata.
  OcrDocument withEditableText(String pageId, String value) {
    final page = pages[pageId];
    if (page == null) {
      throw ArgumentError.value(pageId, 'pageId', 'Page OCR is unavailable.');
    }
    return withPage(page.withEditableText(value));
  }
}
