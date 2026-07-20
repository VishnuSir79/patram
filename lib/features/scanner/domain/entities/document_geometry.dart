/// A point expressed relative to an image's oriented width and height.
final class NormalizedPoint {
  /// Creates a normalized point.
  const NormalizedPoint({required this.x, required this.y})
    : assert(x >= 0 && x <= 1),
      assert(y >= 0 && y <= 1);

  /// Creates a point while constraining platform or gesture input to the image.
  factory NormalizedPoint.clamped({required double x, required double y}) {
    return NormalizedPoint(x: x.clamp(0, 1), y: y.clamp(0, 1));
  }

  /// Horizontal position from the oriented image's left edge.
  final double x;

  /// Vertical position from the oriented image's top edge.
  final double y;

  /// Interpolates between this point and [other].
  NormalizedPoint lerp(NormalizedPoint other, double amount) {
    return NormalizedPoint.clamped(
      x: x + ((other.x - x) * amount),
      y: y + ((other.y - y) * amount),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is NormalizedPoint && other.x == x && other.y == y;
  }

  @override
  int get hashCode => Object.hash(x, y);
}

/// Stable identifiers for the four document corners.
enum DocumentCorner { topLeft, topRight, bottomRight, bottomLeft }

/// An ordered quadrilateral in an oriented image.
final class DocumentCorners {
  /// Creates four corners in clockwise page order.
  const DocumentCorners({
    required this.topLeft,
    required this.topRight,
    required this.bottomRight,
    required this.bottomLeft,
  });

  /// Conservative manual-crop starting points when automatic detection fails.
  const DocumentCorners.fallback()
    : topLeft = const NormalizedPoint(x: 0.08, y: 0.06),
      topRight = const NormalizedPoint(x: 0.92, y: 0.06),
      bottomRight = const NormalizedPoint(x: 0.92, y: 0.94),
      bottomLeft = const NormalizedPoint(x: 0.08, y: 0.94);

  /// Top-left page corner.
  final NormalizedPoint topLeft;

  /// Top-right page corner.
  final NormalizedPoint topRight;

  /// Bottom-right page corner.
  final NormalizedPoint bottomRight;

  /// Bottom-left page corner.
  final NormalizedPoint bottomLeft;

  /// Points in clockwise page order.
  List<NormalizedPoint> get points => [
    topLeft,
    topRight,
    bottomRight,
    bottomLeft,
  ];

  /// Signed normalized area of the quadrilateral.
  double get signedArea {
    var sum = 0.0;
    final values = points;
    for (var index = 0; index < values.length; index += 1) {
      final current = values[index];
      final next = values[(index + 1) % values.length];
      sum += (current.x * next.y) - (next.x * current.y);
    }
    return sum / 2;
  }

  /// Whether the corners form a usable, convex crop in clockwise image order.
  bool get isValid {
    if (signedArea.abs() < 0.02) {
      return false;
    }

    final values = points;
    double? direction;
    for (var index = 0; index < values.length; index += 1) {
      final a = values[index];
      final b = values[(index + 1) % values.length];
      final c = values[(index + 2) % values.length];
      final cross = ((b.x - a.x) * (c.y - b.y)) - ((b.y - a.y) * (c.x - b.x));
      if (cross.abs() < 0.0001) {
        return false;
      }
      final currentDirection = cross.sign;
      direction ??= currentDirection;
      if (direction != currentDirection) {
        return false;
      }
    }
    return true;
  }

  /// Returns the point represented by [corner].
  NormalizedPoint pointFor(DocumentCorner corner) {
    return switch (corner) {
      DocumentCorner.topLeft => topLeft,
      DocumentCorner.topRight => topRight,
      DocumentCorner.bottomRight => bottomRight,
      DocumentCorner.bottomLeft => bottomLeft,
    };
  }

  /// Replaces one corner without changing the other three.
  DocumentCorners replace(DocumentCorner corner, NormalizedPoint point) {
    return DocumentCorners(
      topLeft: corner == DocumentCorner.topLeft ? point : topLeft,
      topRight: corner == DocumentCorner.topRight ? point : topRight,
      bottomRight: corner == DocumentCorner.bottomRight ? point : bottomRight,
      bottomLeft: corner == DocumentCorner.bottomLeft ? point : bottomLeft,
    );
  }

  /// Rotates the quadrilateral clockwise with the underlying image.
  DocumentCorners rotateClockwise() {
    NormalizedPoint rotate(NormalizedPoint point) {
      return NormalizedPoint(x: 1 - point.y, y: point.x);
    }

    return DocumentCorners(
      topLeft: rotate(bottomLeft),
      topRight: rotate(topLeft),
      bottomRight: rotate(topRight),
      bottomLeft: rotate(bottomRight),
    );
  }

  /// Smoothly interpolates between two detection proposals.
  DocumentCorners lerp(DocumentCorners other, double amount) {
    return DocumentCorners(
      topLeft: topLeft.lerp(other.topLeft, amount),
      topRight: topRight.lerp(other.topRight, amount),
      bottomRight: bottomRight.lerp(other.bottomRight, amount),
      bottomLeft: bottomLeft.lerp(other.bottomLeft, amount),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is DocumentCorners &&
        other.topLeft == topLeft &&
        other.topRight == topRight &&
        other.bottomRight == bottomRight &&
        other.bottomLeft == bottomLeft;
  }

  @override
  int get hashCode {
    return Object.hash(topLeft, topRight, bottomRight, bottomLeft);
  }
}

/// Pixel dimensions of an image after its current orientation is applied.
final class DocumentImageSize {
  /// Creates positive pixel dimensions.
  const DocumentImageSize({required this.width, required this.height})
    : assert(width > 0),
      assert(height > 0);

  /// Pixel width.
  final int width;

  /// Pixel height.
  final int height;

  /// Width-to-height ratio.
  double get aspectRatio => width / height;

  /// Dimensions after a clockwise quarter turn.
  DocumentImageSize get rotated {
    return DocumentImageSize(width: height, height: width);
  }
}
