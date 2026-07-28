import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patram/features/ocr/domain/entities/ocr_document.dart';
import 'package:patram/features/ocr/presentation/pages/ocr_success_page.dart';
import 'package:patram/features/ocr/presentation/widgets/ocr_progress_panel.dart';

void main() {
  testWidgets('progress panel exposes current page and overall progress', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: OcrProgressPanel(
            currentPageNumber: 2,
            totalPages: 4,
            completedPages: 1,
            progress: 0.25,
            isCancelling: false,
          ),
        ),
      ),
    );

    expect(find.text('Reading page 2 of 4'), findsOneWidget);
    expect(find.text('1 of 4 pages complete'), findsOneWidget);
    expect(find.text('25%'), findsOneWidget);
  });

  testWidgets('success page explains separate editable text storage', (
    tester,
  ) async {
    var returned = false;
    await tester.pumpWidget(
      MaterialApp(
        home: OcrSuccessPage(
          document: OcrDocument(
            sessionId: 'session-1',
            sessionCreatedAt: DateTime.utc(2026, 7, 20),
            pageOrder: const [],
            pages: const {},
          ),
          onCreatePdf: () {},
          onBackToPages: () => returned = true,
        ),
      ),
    );

    expect(find.text('Your text is ready'), findsOneWidget);
    expect(
      find.textContaining('stored separately from your images'),
      findsOneWidget,
    );
    await tester.tap(find.text('Back to Pages'));
    expect(returned, isTrue);
  });
}
