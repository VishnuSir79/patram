import 'package:patram/features/pdf/domain/entities/pdf_export.dart';

/// Read-only bridge from reviewed text storage into PDF-owned contracts.
abstract interface class PdfSearchTextRepository {
  /// Returns final reviewed text for one page, or null when unavailable.
  PdfSearchText? readPageText(String sessionId, String pageId);
}
