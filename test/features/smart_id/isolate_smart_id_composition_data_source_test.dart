import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as image;
import 'package:patram/features/smart_id/data/datasources/isolate_smart_id_composition_data_source.dart';
import 'package:patram/features/smart_id/data/datasources/smart_id_composition_data_source.dart';
import 'package:patram/features/smart_id/domain/entities/smart_id_layout.dart';

void main() {
  test('composes front and back into a stable 300-DPI A4 raster', () async {
    final directory = await Directory.systemTemp.createTemp(
      'patram-smart-id-test-',
    );
    addTearDown(() async {
      if (directory.existsSync()) {
        await directory.delete(recursive: true);
      }
    });
    final front = await _writeColorImage(
      directory,
      'front.png',
      image.ColorRgb8(220, 30, 30),
    );
    final back = await _writeColorImage(
      directory,
      'back.png',
      image.ColorRgb8(30, 40, 220),
    );
    final output = '${directory.path}${Platform.pathSeparator}a4.jpg';
    const dataSource = IsolateSmartIdCompositionDataSource();

    final result = await dataSource.compose(
      SmartIdCompositionDataRequest(
        outputPath: output,
        inputs: [
          SmartIdCompositionInputData(
            path: front.path,
            quarterTurns: 0,
            leftMillimeters: 62.2,
            topMillimeters: 10,
            widthMillimeters: 85.6,
            heightMillimeters: 53.98,
          ),
          SmartIdCompositionInputData(
            path: back.path,
            quarterTurns: 0,
            leftMillimeters: 62.2,
            topMillimeters: 76,
            widthMillimeters: 85.6,
            heightMillimeters: 53.98,
          ),
        ],
      ),
    );

    expect(result.width, SmartIdA4Page.pixelWidth);
    expect(result.height, SmartIdA4Page.pixelHeight);
    final composed = image.decodeJpg(await File(result.path).readAsBytes());
    expect(composed, isNotNull);
    expect(composed!.width, SmartIdA4Page.pixelWidth);
    expect(composed.height, SmartIdA4Page.pixelHeight);
    final frontPixel = composed.getPixel(1240, _millimetersToPixels(35));
    final backPixel = composed.getPixel(1240, _millimetersToPixels(101));
    final marginPixel = composed.getPixel(20, 20);
    expect(frontPixel.r, greaterThan(frontPixel.b));
    expect(backPixel.b, greaterThan(backPixel.r));
    expect(marginPixel.r, greaterThan(245));
    expect(marginPixel.g, greaterThan(245));
    expect(marginPixel.b, greaterThan(245));

    await dataSource.discard(result.path);
    expect(File(result.path).existsSync(), isFalse);
  });
}

int _millimetersToPixels(double value) {
  return (value * (SmartIdA4Page.pixelWidth / SmartIdA4Page.widthMillimeters))
      .round();
}

Future<File> _writeColorImage(
  Directory directory,
  String name,
  image.Color color,
) async {
  final source = image.Image(width: 500, height: 315)..clear(color);
  final file = File('${directory.path}${Platform.pathSeparator}$name');
  await file.writeAsBytes(image.encodePng(source), flush: true);
  return file;
}
