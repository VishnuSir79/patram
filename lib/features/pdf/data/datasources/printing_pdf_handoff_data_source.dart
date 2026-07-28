import 'dart:typed_data';

import 'package:patram/features/pdf/data/datasources/pdf_data_source.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

/// Uses the Flutter printing plugin for explicit system share and print UI.
final class PrintingPdfHandoffDataSource implements PdfHandoffDataSource {
  @override
  Future<bool> print(Uint8List bytes, String fileName, String paperSize) async {
    try {
      final format = paperSize == 'letter'
          ? PdfPageFormat.letter
          : PdfPageFormat.a4;
      return await Printing.layoutPdf(
        name: fileName,
        format: format,
        dynamicLayout: false,
        onLayout: (format) => bytes,
      );
    } on Object {
      throw const PdfDataException('pdf_print_failed');
    }
  }

  @override
  Future<bool> share(Uint8List bytes, String fileName) async {
    try {
      return await Printing.sharePdf(bytes: bytes, filename: fileName);
    } on Object {
      throw const PdfDataException('pdf_share_failed');
    }
  }
}
