/// Explicit Android handoff for user-approved OCR text.
abstract interface class OcrTextExportRepository {
  Future<void> shareText({required String title, required String text});
}
