import 'package:flutter_test/flutter_test.dart';
import 'package:patram/features/document_session/domain/entities/session_image.dart';
import 'package:patram/features/image_enhancement/domain/usecases/build_enhancement_parameters.dart';

void main() {
  test('defines a bounded deterministic recipe for every stable filter', () {
    const build = BuildEnhancementParameters();

    for (final filter in SessionEnhancementFilter.values) {
      final parameters = build(filter);
      expect(parameters.adaptiveContrast, inInclusiveRange(0, 1));
      expect(parameters.adaptiveBrightness, inInclusiveRange(0, 1));
      expect(parameters.shadowRemoval, inInclusiveRange(0, 1));
      expect(parameters.highlightRecovery, inInclusiveRange(0, 1));
      expect(parameters.noiseReduction, inInclusiveRange(0, 1));
      expect(parameters.backgroundWhitening, inInclusiveRange(0, 1));
      expect(parameters.sharpening, inInclusiveRange(0, 1));
      expect(parameters.colorSaturation, inInclusiveRange(0, 1));
    }

    expect(
      build(SessionEnhancementFilter.original),
      SessionEnhancementParameters.original,
    );
    expect(
      build(SessionEnhancementFilter.magicColor).colorSaturation,
      greaterThan(build(SessionEnhancementFilter.color).colorSaturation),
    );
    expect(build(SessionEnhancementFilter.photo).backgroundWhitening, isZero);
    final ultra = build(SessionEnhancementFilter.ultra);
    expect(
      ultra.shadowRemoval,
      greaterThan(build(SessionEnhancementFilter.auto).shadowRemoval),
    );
    expect(
      ultra.highlightRecovery,
      greaterThan(build(SessionEnhancementFilter.auto).highlightRecovery),
    );
    expect(
      ultra.backgroundWhitening,
      greaterThan(build(SessionEnhancementFilter.auto).backgroundWhitening),
    );
    expect(
      ultra.sharpening,
      greaterThan(build(SessionEnhancementFilter.magicColor).sharpening),
    );
  });
}
