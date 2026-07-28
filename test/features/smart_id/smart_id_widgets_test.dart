import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patram/features/smart_id/domain/entities/smart_id_document.dart';
import 'package:patram/features/smart_id/presentation/pages/smart_id_type_page.dart';
import 'package:patram/features/smart_id/presentation/widgets/smart_id_layout_controls.dart';

void main() {
  testWidgets('type selection is explicit and exposes every supported ID', (
    tester,
  ) async {
    SmartIdType? selected;
    await tester.pumpWidget(
      MaterialApp(
        home: SmartIdTypePage(onSelected: (value) => selected = value),
      ),
    );

    expect(find.text('Choose ID type'), findsOneWidget);
    expect(find.textContaining('does not identify'), findsOneWidget);
    expect(find.text('Aadhaar Card'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Vehicle RC'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Vehicle RC'), findsOneWidget);
    await tester.tap(find.text('Vehicle RC'));
    expect(selected, SmartIdType.vehicleRc);
  });

  testWidgets('layout controls report orientation and margin changes', (
    tester,
  ) async {
    SmartIdOrientation? orientation;
    double? margin;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SmartIdLayoutControls(
            orientation: SmartIdOrientation.landscape,
            marginMillimeters: 10,
            enabled: true,
            onOrientationChanged: (value) => orientation = value,
            onMarginChanged: (value) => margin = value,
          ),
        ),
      ),
    );

    await tester.tap(find.text('Portrait'));
    expect(orientation, SmartIdOrientation.portrait);
    final slider = tester.widget<Slider>(find.byType(Slider));
    slider.onChanged?.call(20);
    expect(margin, 20);
  });
}
