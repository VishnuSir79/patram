import 'package:patram/features/ocr/domain/entities/ocr_document.dart';
import 'package:patram/features/ocr/domain/entities/ocr_failure.dart';
import 'package:patram/features/ocr/domain/repositories/ocr_result_repository.dart';

/// Creates and retains an empty page-ordered OCR document.
final class CreateOcrDocument {
  /// Creates the use case.
  const CreateOcrDocument(this._repository);

  final OcrResultRepository _repository;

  /// Creates a new document for an approved page order.
  OcrDocument call({
    required String sessionId,
    required DateTime sessionCreatedAt,
    required List<String> pageOrder,
  }) {
    final document = OcrDocument(
      sessionId: sessionId,
      sessionCreatedAt: sessionCreatedAt.toUtc(),
      pageOrder: pageOrder,
      pages: const {},
    );
    _repository.save(document);
    return document;
  }
}

/// Retains one recognized page without touching image state.
final class SaveOcrPage {
  /// Creates the use case.
  const SaveOcrPage(this._repository);

  final OcrResultRepository _repository;

  /// Stores [page] in [document] and returns the updated snapshot.
  OcrDocument call(OcrDocument document, OcrPageText page) {
    try {
      final updated = document.withPage(page);
      _repository.save(updated);
      return updated;
    } on ArgumentError {
      throw OcrFailure(
        kind: OcrFailureKind.storageFailed,
        code: 'ocr_page_order_mismatch',
        pageId: page.pageId,
      );
    }
  }
}

/// Updates the user-controlled text while preserving recognizer output.
final class UpdateEditableOcrText {
  /// Creates the use case.
  const UpdateEditableOcrText(this._repository);

  final OcrResultRepository _repository;

  /// Stores a non-destructive text edit and returns the updated snapshot.
  OcrDocument call(OcrDocument document, String pageId, String value) {
    try {
      final updated = document.withEditableText(pageId, value);
      _repository.save(updated);
      return updated;
    } on ArgumentError {
      throw OcrFailure(
        kind: OcrFailureKind.storageFailed,
        code: 'ocr_page_text_unavailable',
        pageId: pageId,
      );
    }
  }
}

/// Reads retained OCR for a source session.
final class LoadOcrDocument {
  /// Creates the use case.
  const LoadOcrDocument(this._repository);

  final OcrResultRepository _repository;

  /// Returns the latest OCR snapshot for [sessionId].
  OcrDocument? call(String sessionId) => _repository.read(sessionId);
}
