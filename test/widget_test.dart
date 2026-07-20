import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patram/app/app.dart';

void main() {
  testWidgets('opens the empty library as the initial route', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: PatramApp()));
    await tester.pumpAndSettle();

    expect(find.text('Patram'), findsOneWidget);
    expect(find.text('Search your documents'), findsOneWidget);
    expect(find.text('No documents yet'), findsOneWidget);
    expect(find.text('Scan Document'), findsOneWidget);
    expect(find.byIcon(Icons.settings_outlined), findsOneWidget);
  });

  testWidgets('search action focuses the library search field', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: PatramApp()));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Search documents'));
    await tester.pump();

    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.focusNode?.hasFocus, isTrue);
  });
}
