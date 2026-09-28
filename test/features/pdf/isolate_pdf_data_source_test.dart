import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as image;
import 'package:patram/features/pdf/data/datasources/isolate_pdf_data_source.dart';
import 'package:patram/features/pdf/data/datasources/pdf_data_source.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'worker isolate generates a multi-page searchable PDF in order',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'patram-pdf-test-',
      );
      addTearDown(() async {
        if (directory.existsSync()) {
          await directory.delete(recursive: true);
        }
      });
      final first = await _writeImage(directory, 'first.jpg', 80);
      final second = await _writeImage(directory, 'second.jpg', 180);
      final dataSource = IsolatePdfDataSource();
      final events = await dataSource
          .generate(
            PdfDataRequest(
              exportId: 'export-1',
              fileName: 'Patram-Document.pdf',
              paperSize: 'a4',
              marginMillimeters: 10,
              compression: 'medium',
              searchable: true,
              pages: [
                _page(first.path, 0, 'First searchable page'),
                _page(second.path, 1, 'दूसरा पृष्ठ'),
              ],
            ),
          )
          .toList();

      final progress = events.whereType<PdfDataProgress>().toList();
      final completed = events.whereType<PdfDataCompleted>().single;
      expect(progress.map((event) => event.currentPageIndex), [0, 1]);
      expect(progress.last.completedPages, 2);
      expect(progress.last.progress, 0.9);
      expect(
        completed.bytes.sublist(0, 4),
        Uint8List.fromList('%PDF'.codeUnits),
      );
      expect(completed.bytes.length, greaterThan(1000));
    },
  );

  test('worker isolate completes a 100-page PDF in page order', () async {
    final directory = await Directory.systemTemp.createTemp(
      'patram-pdf-100-test-',
    );
    addTearDown(() async {
      if (directory.existsSync()) {
        await directory.delete(recursive: true);
      }
    });
    final source = await _writeImage(directory, 'source.jpg', 220);
    final dataSource = IsolatePdfDataSource();
    final stopwatch = Stopwatch()..start();
    final events = await dataSource
        .generate(
          PdfDataRequest(
            exportId: 'export-100',
            fileName: 'Patram-100-Pages.pdf',
            paperSize: 'a4',
            marginMillimeters: 10,
            compression: 'high',
            searchable: false,
            pages: List.generate(
              100,
              (index) => PdfPageData(
                path: source.path,
                pageIndex: index,
                rotationDegrees: 0,
                searchText: null,
              ),
            ),
          ),
        )
        .toList();
    stopwatch.stop();

    final progress = events.whereType<PdfDataProgress>().toList();
    final completed = events.whereType<PdfDataCompleted>().single;
    expect(progress, hasLength(100));
    expect(progress.last.currentPageIndex, 99);
    expect(progress.last.completedPages, 100);
    expect(completed.bytes.sublist(0, 4), Uint8List.fromList('%PDF'.codeUnits));
    expect(stopwatch.elapsed, lessThan(const Duration(minutes: 1)));
  });
}

PdfPageData _page(String path, int index, String text) {
  return PdfPageData(
    path: path,
    pageIndex: index,
    rotationDegrees: index == 0 ? 0 : 90,
    searchText: PdfSearchTextData(
      text: text,
      hasExactLineMapping: false,
      lines: const [],
    ),
  );
}

Future<File> _writeImage(Directory directory, String name, int shade) async {
  final value = shade.clamp(0, 255);
  final source = image.Image(width: 240, height: 320)
    ..clear(image.ColorRgb8(value, value, value));
  final file = File('${directory.path}${Platform.pathSeparator}$name');
  await file.writeAsBytes(image.encodeJpg(source, quality: 90), flush: true);
  return file;
}
