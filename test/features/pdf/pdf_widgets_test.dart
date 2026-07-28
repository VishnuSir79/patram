import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patram/features/pdf/domain/entities/pdf_export.dart';
import 'package:patram/features/pdf/presentation/widgets/pdf_export_options.dart';
import 'package:patram/features/pdf/presentation/widgets/pdf_progress_panel.dart';
import 'package:patram/features/pdf/presentation/widgets/pdf_result_panel.dart';

void main() {
  testWidgets('export options expose supported formats and privacy state', (
    tester,
  ) async {
    var configuration = PdfExportConfiguration.defaults.copyWith(
      contentMode: PdfContentMode.imageOnly,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: PdfExportOptions(
              configuration: configuration,
              searchableAvailable: false,
              premiumEnabled: true,
              onChanged: (value) => configuration = value,
            ),
          ),
        ),
      ),
    );

    expect(find.text('A4'), findsOneWidget);
    expect(find.text('Medium — balanced'), findsOneWidget);
    expect(find.text('Image PDF'), findsOneWidget);
    expect(find.textContaining('requires reviewed text'), findsOneWidget);
  });

  testWidgets('free PDF options disclose and lock Premium compression', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: PdfExportOptions(
              configuration: PdfExportConfiguration.defaults,
              searchableAvailable: true,
              premiumEnabled: false,
              onChanged: (_) {},
              onUpgrade: () {},
            ),
          ),
        ),
      ),
    );

    expect(
      find.textContaining('Free exports use balanced compression'),
      findsOneWidget,
    );
    expect(find.text('Upgrade'), findsOneWidget);
  });

  testWidgets('progress and result panels report accessible export state', (
    tester,
  ) async {
    final artifact = PdfArtifact(
      Uint8List(2048),
      exportId: 'export-1',
      fileName: 'Patram-Document.pdf',
      pageCount: 2,
    );
    addTearDown(artifact.clear);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            children: [
              const PdfProgressPanel(
                currentPageNumber: 2,
                completedPages: 1,
                totalPages: 2,
                progress: 0.45,
                isCancelling: false,
              ),
              PdfResultPanel(artifact: artifact),
            ],
          ),
        ),
      ),
    );

    expect(find.text('Composing page 2 of 2'), findsOneWidget);
    expect(find.text('45%'), findsOneWidget);
    expect(find.text('PDF ready'), findsOneWidget);
    expect(find.textContaining('outside Patram’s protection'), findsOneWidget);
  });
}
