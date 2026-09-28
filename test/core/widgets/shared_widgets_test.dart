import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patram/app/theme/app_theme.dart';
import 'package:patram/core/widgets/app_search_bar.dart';
import 'package:patram/core/widgets/document_card.dart';
import 'package:patram/core/widgets/error_view.dart';
import 'package:patram/core/widgets/patram_app_bar.dart';
import 'package:patram/core/widgets/patram_scaffold.dart';
import 'package:patram/core/widgets/primary_button.dart';
import 'package:patram/core/widgets/secondary_button.dart';

void main() {
  testWidgets('search bar exposes its purpose and reports query changes', (
    tester,
  ) async {
    var query = '';
    final controller = TextEditingController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _WidgetHost(
        child: AppSearchBar(
          hintText: 'Search your documents',
          semanticLabel: 'Search documents',
          controller: controller,
          onChanged: (value) => query = value,
        ),
      ),
    );

    expect(find.bySemanticsLabel('Search documents'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'passport');
    expect(query, 'passport');
    await tester.pump();
    await tester.tap(find.byTooltip('Clear search'));
    expect(query, isEmpty);
    expect(controller.text, isEmpty);
  });

  testWidgets('buttons expose accessible states and invoke actions', (
    tester,
  ) async {
    var primaryInvocations = 0;
    var secondaryInvocations = 0;

    await tester.pumpWidget(
      _WidgetHost(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PrimaryButton(
              label: 'Save document',
              onPressed: () => primaryInvocations += 1,
            ),
            SecondaryButton(
              label: 'Cancel',
              onPressed: () => secondaryInvocations += 1,
            ),
          ],
        ),
      ),
    );

    await tester.tap(find.bySemanticsLabel('Save document'));
    await tester.tap(find.bySemanticsLabel('Cancel'));
    expect(primaryInvocations, 1);
    expect(secondaryInvocations, 1);

    await tester.pumpWidget(
      const _WidgetHost(
        child: PrimaryButton(
          label: 'Save document',
          onPressed: null,
          isLoading: true,
        ),
      ),
    );

    final semantics = tester.getSemantics(
      find.bySemanticsLabel('Save document'),
    );
    expect(semantics.flagsCollection.isEnabled, Tristate.isFalse);
    expect(semantics.value, 'In progress');
  });

  testWidgets('document card remains usable on a narrow scaled display', (
    tester,
  ) async {
    var opened = false;

    await tester.pumpWidget(
      _WidgetHost(
        width: 240,
        textScaler: const TextScaler.linear(2),
        child: DocumentCard(
          title: 'A long document title that must remain bounded',
          supportingText: 'Searchable supporting text from the document.',
          metadata: '4 pages',
          onTap: () => opened = true,
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    await tester.tap(
      find.bySemanticsLabel(
        'A long document title that must remain bounded. '
        'Searchable supporting text from the document. 4 pages',
      ),
    );
    expect(opened, isTrue);
  });

  testWidgets('error view provides a user-initiated recovery action', (
    tester,
  ) async {
    var retried = false;

    await tester.pumpWidget(
      _WidgetHost(
        child: ErrorView(
          title: 'Document could not be opened',
          message: 'Your document is still safe on this device.',
          retryLabel: 'Try again',
          onRetry: () => retried = true,
        ),
      ),
    );

    expect(
      find.bySemanticsLabel(
        'Document could not be opened. '
        'Your document is still safe on this device.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.bySemanticsLabel('Try again'));
    expect(retried, isTrue);
  });

  testWidgets('Patram page frame exposes the route title as a heading', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: PatramScaffold(
          appBar: PatramAppBar(title: 'Library'),
          body: SizedBox.expand(),
        ),
      ),
    );

    final semantics = tester.getSemantics(find.text('Library'));
    expect(semantics.flagsCollection.isHeader, isTrue);
  });
}

class _WidgetHost extends StatelessWidget {
  const _WidgetHost({
    required this.child,
    this.width = 400,
    this.textScaler = TextScaler.noScaling,
  });

  final Widget child;
  final double width;
  final TextScaler textScaler;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      theme: AppTheme.light,
      home: MediaQuery(
        data: MediaQueryData(textScaler: textScaler),
        child: Scaffold(
          body: Align(
            alignment: Alignment.topCenter,
            child: SizedBox(width: width, child: child),
          ),
        ),
      ),
    );
  }
}
