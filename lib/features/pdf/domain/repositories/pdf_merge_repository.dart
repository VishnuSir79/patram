/// Android document-boundary operations required by Premium PDF merge.
abstract interface class PdfMergeRepository {
  Future<List<Uri>> selectSources();

  Future<Uri> merge(List<Uri> sources);

  Future<void> share(Uri output);

  Future<void> clearTemporaryFiles();
}
