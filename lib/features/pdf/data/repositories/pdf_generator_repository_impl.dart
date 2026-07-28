import 'package:patram/features/pdf/data/datasources/pdf_data_source.dart';
import 'package:patram/features/pdf/domain/entities/pdf_export.dart';
import 'package:patram/features/pdf/domain/entities/pdf_failure.dart';
import 'package:patram/features/pdf/domain/repositories/pdf_generator_repository.dart';

/// Maps the isolate data boundary into stable PDF domain events.
final class PdfGeneratorRepositoryImpl implements PdfGeneratorRepository {
  /// Creates the repository.
  const PdfGeneratorRepositoryImpl(this._dataSource);

  final PdfDataSource _dataSource;

  @override
  Future<void> cancel(String exportId) async {
    try {
      await _dataSource.cancel(exportId);
    } on PdfDataException catch (error) {
      throw _mapFailure(error);
    }
  }

  @override
  Stream<PdfGenerationEvent> generate(PdfExportRequest request) async* {
    final dataRequest = PdfDataRequest(
      exportId: request.exportId,
      fileName: request.fileName,
      paperSize: request.configuration.paperSize.name,
      marginMillimeters: request.configuration.marginMillimeters,
      compression: request.configuration.compression.name,
      searchable:
          request.configuration.contentMode == PdfContentMode.searchable,
      watermarkText: request.watermarkText,
      pages: request.pages.map(_mapPage).toList(growable: false),
    );
    try {
      await for (final event in _dataSource.generate(dataRequest)) {
        switch (event) {
          case PdfDataProgress():
            yield PdfGenerationProgress(
              currentPageIndex: event.currentPageIndex,
              completedPages: event.completedPages,
              totalPages: event.totalPages,
              progress: event.progress,
            );
          case PdfDataCompleted():
            yield PdfGenerationCompleted(
              PdfArtifact(
                event.bytes,
                exportId: request.exportId,
                fileName: request.fileName,
                pageCount: request.pages.length,
              ),
            );
        }
      }
    } on PdfDataException catch (error) {
      throw _mapFailure(error);
    }
  }

  PdfPageData _mapPage(PdfPageSource page) {
    final searchText = page.searchText;
    return PdfPageData(
      path: page.imageUri.toFilePath(),
      pageIndex: page.pageIndex,
      rotationDegrees: page.rotationDegrees,
      searchText: searchText != null
          ? PdfSearchTextData(
              text: searchText.text,
              hasExactLineMapping: searchText.hasExactLineMapping,
              lines: searchText.lines
                  .map(
                    (line) => PdfTextLineData(
                      text: line.text,
                      left: line.bounds?.left,
                      top: line.bounds?.top,
                      right: line.bounds?.right,
                      bottom: line.bounds?.bottom,
                    ),
                  )
                  .toList(growable: false),
            )
          : null,
    );
  }

  PdfFailure _mapFailure(PdfDataException error) {
    final kind = switch (error.code) {
      'pdf_cancelled' => PdfFailureKind.cancelled,
      'pdf_image_unavailable' => PdfFailureKind.imageUnavailable,
      'pdf_reviewed_text_unavailable' => PdfFailureKind.textUnavailable,
      _ => PdfFailureKind.generationFailed,
    };
    return PdfFailure(kind: kind, code: error.code);
  }
}
