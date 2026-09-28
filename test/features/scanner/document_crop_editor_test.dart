import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patram/features/scanner/domain/entities/captured_page.dart';
import 'package:patram/features/scanner/domain/entities/document_detection.dart';
import 'package:patram/features/scanner/domain/entities/document_geometry.dart';
import 'package:patram/features/scanner/domain/entities/prepared_page.dart';
import 'package:patram/features/scanner/presentation/widgets/document_crop_editor.dart';

void main() {
  testWidgets('shows a magnifier while a crop corner is dragged', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 360,
            height: 600,
            child: DocumentCropEditor(
              draft: _draft(),
              onCornerChanged: (_, _) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final gesture = await tester.startGesture(
      tester.getCenter(find.bySemanticsLabel('Top left crop corner')),
    );
    await gesture.moveBy(const Offset(8, 8));
    await tester.pump();

    expect(find.bySemanticsLabel('Magnified crop corner'), findsOneWidget);

    await gesture.up();
    await tester.pump();
    expect(find.bySemanticsLabel('Magnified crop corner'), findsNothing);
  });
}

CropReviewDraft _draft() {
  final bytes = Uint8List.fromList(
    base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
    ),
  );
  final createdAt = DateTime.utc(2026, 7, 30);
  final original = CapturedPage(
    uri: Uri.file('original.jpg'),
    source: CapturedPageSource.camera,
    createdAt: createdAt,
  );
  const size = DocumentImageSize(width: 1200, height: 1600);
  const corners = DocumentCorners.fallback();
  return CropReviewDraft(
    original: original,
    analysis: DetectedDocument(
      detection: DocumentDetection(
        corners: corners,
        confidence: 0.9,
        observedAt: createdAt,
      ),
      imageSize: size,
      previewBytes: bytes,
    ),
    corners: corners,
    automaticCrop: PreparedPage(
      uri: original.uri,
      source: original.source,
      createdAt: createdAt,
      imageSize: size,
    ),
    quarterTurns: 0,
    wasManuallyAdjusted: false,
  );
}
