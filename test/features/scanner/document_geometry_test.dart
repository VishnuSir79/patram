import 'package:flutter_test/flutter_test.dart';
import 'package:patram/features/scanner/domain/entities/document_geometry.dart';

void main() {
  test('fallback corners form a valid document', () {
    expect(const DocumentCorners.fallback().isValid, isTrue);
  });

  test('four clockwise rotations restore the original corners', () {
    const original = DocumentCorners(
      topLeft: NormalizedPoint(x: 0.1, y: 0.2),
      topRight: NormalizedPoint(x: 0.8, y: 0.1),
      bottomRight: NormalizedPoint(x: 0.9, y: 0.7),
      bottomLeft: NormalizedPoint(x: 0.2, y: 0.9),
    );

    final rotated = original
        .rotateClockwise()
        .rotateClockwise()
        .rotateClockwise()
        .rotateClockwise();

    for (var index = 0; index < original.points.length; index += 1) {
      expect(rotated.points[index].x, closeTo(original.points[index].x, 1e-12));
      expect(rotated.points[index].y, closeTo(original.points[index].y, 1e-12));
    }
  });

  test('crossed corners cannot be confirmed as a crop', () {
    const crossed = DocumentCorners(
      topLeft: NormalizedPoint(x: 0.1, y: 0.1),
      topRight: NormalizedPoint(x: 0.9, y: 0.9),
      bottomRight: NormalizedPoint(x: 0.9, y: 0.1),
      bottomLeft: NormalizedPoint(x: 0.1, y: 0.9),
    );

    expect(crossed.isValid, isFalse);
  });
}
