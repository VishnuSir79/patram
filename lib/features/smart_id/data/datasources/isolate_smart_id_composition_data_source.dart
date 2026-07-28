import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'package:image/image.dart' as image;
import 'package:patram/features/smart_id/data/datasources/smart_id_composition_data_source.dart';
import 'package:patram/features/smart_id/domain/entities/smart_id_layout.dart';

/// 300-DPI A4 compositor running all expensive pixel work off the UI isolate.
final class IsolateSmartIdCompositionDataSource
    implements SmartIdCompositionDataSource {
  /// Creates the compositor.
  const IsolateSmartIdCompositionDataSource();

  @override
  Future<SmartIdCompositionDataResult> compose(
    SmartIdCompositionDataRequest request,
  ) async {
    final arguments = <String, Object>{
      'outputPath': request.outputPath,
      'inputs': request.inputs
          .map(
            (input) => <String, Object>{
              'path': input.path,
              'quarterTurns': input.quarterTurns,
              'left': input.leftMillimeters,
              'top': input.topMillimeters,
              'width': input.widthMillimeters,
              'height': input.heightMillimeters,
            },
          )
          .toList(growable: false),
    };
    try {
      final result = await Isolate.run(() => _composeA4(arguments));
      return SmartIdCompositionDataResult(
        path: result['path']! as String,
        width: result['width']! as int,
        height: result['height']! as int,
      );
    } on Object {
      for (final path in [
        request.outputPath,
        '${request.outputPath}.partial',
      ]) {
        final file = File(path);
        if (await file.exists()) {
          await file.delete();
        }
      }
      rethrow;
    }
  }

  @override
  Future<void> discard(String path) async {
    final file = File(path);
    if (await file.exists()) {
      await file.delete();
    }
  }
}

Map<String, Object> _composeA4(Map<String, Object> arguments) {
  final outputPath = arguments['outputPath']! as String;
  final inputs = arguments['inputs']! as List<Object?>;
  final canvas = image.Image(
    width: SmartIdA4Page.pixelWidth,
    height: SmartIdA4Page.pixelHeight,
    numChannels: 3,
  )..clear(image.ColorRgb8(255, 255, 255));
  final pixelsPerMillimeter =
      SmartIdA4Page.pixelWidth / SmartIdA4Page.widthMillimeters;

  for (final rawInput in inputs) {
    final input = rawInput! as Map<String, Object>;
    final bytes = File(input['path']! as String).readAsBytesSync();
    var decoded = image.decodeImage(bytes);
    if (decoded == null) {
      throw const FormatException('Smart ID source image is invalid.');
    }
    final quarterTurns = input['quarterTurns']! as int;
    if (quarterTurns != 0) {
      decoded = image.copyRotate(decoded, angle: quarterTurns * 90);
    }
    final targetWidth = max(
      1,
      ((input['width']! as double) * pixelsPerMillimeter).round(),
    );
    final targetHeight = max(
      1,
      ((input['height']! as double) * pixelsPerMillimeter).round(),
    );
    final scale = min(
      targetWidth / decoded.width,
      targetHeight / decoded.height,
    );
    final renderedWidth = max(1, (decoded.width * scale).round());
    final renderedHeight = max(1, (decoded.height * scale).round());
    final rendered = image.copyResize(
      decoded,
      width: renderedWidth,
      height: renderedHeight,
      interpolation: image.Interpolation.cubic,
    );
    final placementX = ((input['left']! as double) * pixelsPerMillimeter)
        .round();
    final placementY = ((input['top']! as double) * pixelsPerMillimeter)
        .round();
    final destinationX = placementX + ((targetWidth - renderedWidth) ~/ 2);
    final destinationY = placementY + ((targetHeight - renderedHeight) ~/ 2);
    image.compositeImage(
      canvas,
      rendered,
      dstX: destinationX,
      dstY: destinationY,
      blend: image.BlendMode.direct,
    );
  }

  final temporaryPath = '$outputPath.partial';
  File(temporaryPath).writeAsBytesSync(
    image.encodeJpg(canvas, quality: 94, chroma: image.JpegChroma.yuv444),
    flush: true,
  );
  final destination = File(outputPath);
  if (destination.existsSync()) {
    destination.deleteSync();
  }
  File(temporaryPath).renameSync(outputPath);
  return <String, Object>{
    'path': outputPath,
    'width': SmartIdA4Page.pixelWidth,
    'height': SmartIdA4Page.pixelHeight,
  };
}
