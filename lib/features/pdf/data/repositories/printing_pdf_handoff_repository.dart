import 'package:patram/features/pdf/data/datasources/pdf_data_source.dart';
import 'package:patram/features/pdf/domain/entities/pdf_export.dart';
import 'package:patram/features/pdf/domain/entities/pdf_failure.dart';
import 'package:patram/features/pdf/domain/repositories/pdf_handoff_repository.dart';

/// Maps system printing plugin outcomes into PDF domain failures.
final class PrintingPdfHandoffRepository implements PdfHandoffRepository {
  /// Creates the repository.
  const PrintingPdfHandoffRepository(this._dataSource);

  final PdfHandoffDataSource _dataSource;

  @override
  Future<bool> print(
    PdfArtifact artifact,
    PdfExportConfiguration configuration,
  ) async {
    try {
      return await _dataSource.print(
        artifact.bytes,
        artifact.fileName,
        configuration.paperSize.name,
      );
    } on PdfDataException catch (error) {
      throw PdfFailure(kind: PdfFailureKind.printFailed, code: error.code);
    }
  }

  @override
  Future<bool> share(PdfArtifact artifact) async {
    try {
      return await _dataSource.share(artifact.bytes, artifact.fileName);
    } on PdfDataException catch (error) {
      throw PdfFailure(kind: PdfFailureKind.shareFailed, code: error.code);
    }
  }
}
