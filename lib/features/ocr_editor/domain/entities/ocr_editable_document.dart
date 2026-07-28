import 'package:patram/features/document_session/domain/entities/session_image.dart';
import 'package:patram/features/ocr/domain/entities/ocr_document.dart';

/// Immutable editable representation of one OCR page and its image provenance.
final class OcrEditablePage {
  OcrEditablePage({
    required this.pageId,
    required this.pageIndex,
    required this.image,
    required this.rotationQuarterTurns,
    required this.sourceText,
    required this.text,
    required List<OcrTextLine> lines,
  }) : lines = List.unmodifiable(lines);

  final String pageId;
  final int pageIndex;
  final SessionImageReference image;
  final int rotationQuarterTurns;
  final String sourceText;
  final String text;
  final List<OcrTextLine> lines;

  double? get confidence {
    final values = lines.map((line) => line.confidence).whereType<double>();
    if (values.isEmpty) {
      return null;
    }
    return values.reduce((left, right) => left + right) / values.length;
  }

  OcrEditablePage copyWith({String? text}) {
    return OcrEditablePage(
      pageId: pageId,
      pageIndex: pageIndex,
      image: image,
      rotationQuarterTurns: rotationQuarterTurns,
      sourceText: sourceText,
      text: text ?? this.text,
      lines: lines,
    );
  }
}

/// Immutable user-controlled OCR document; source OCR remains separate.
final class OcrEditableDocument {
  OcrEditableDocument({
    required this.sessionId,
    required this.createdAt,
    required this.title,
    required List<OcrEditablePage> pages,
  }) : assert(pages.isNotEmpty),
       assert(pages.indexed.every((entry) => entry.$1 == entry.$2.pageIndex)),
       pages = List.unmodifiable(pages);

  final String sessionId;
  final DateTime createdAt;
  final String title;
  final List<OcrEditablePage> pages;

  OcrEditableDocument copyWith({String? title, List<OcrEditablePage>? pages}) {
    return OcrEditableDocument(
      sessionId: sessionId,
      createdAt: createdAt,
      title: title ?? this.title,
      pages: pages ?? this.pages,
    );
  }
}

/// Stable selection of one engine-recognized line on an editable page.
final class OcrLineSelection {
  const OcrLineSelection({
    required this.pageId,
    required this.lineIndex,
    required this.textStart,
    required this.textEnd,
  }) : assert(lineIndex >= 0),
       assert(textStart >= 0),
       assert(textEnd >= textStart);

  final String pageId;
  final int lineIndex;
  final int textStart;
  final int textEnd;
}

/// One case-insensitive find result in page order.
final class OcrFindMatch {
  const OcrFindMatch({
    required this.pageId,
    required this.pageIndex,
    required this.start,
    required this.end,
  });

  final String pageId;
  final int pageIndex;
  final int start;
  final int end;
}
