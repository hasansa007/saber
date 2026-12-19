import 'dart:math';
import 'dart:ui';

import 'package:collection/collection.dart';
import 'package:one_dollar_unistroke_recognizer/one_dollar_unistroke_recognizer.dart';

/// Finds the line, circle, ellipse, triangle, quadrilateral, or star
/// that a hand-drawn stroke looks like.
///
/// Unlike [recognizeUnistroke], this keeps the proportions and rotation of
/// what was drawn.
abstract final class ShapeRecognizer {
  /// Shapes smaller than this are more likely to be handwriting.
  static const _minSize = 50.0;

  static const _minScore = 0.8;

  /// Returns the points of the shape, or null if [points] don't look like one.
  /// Every shape except a line ends where it starts.
  static ({List<Offset> points, bool isLine})? recognize(List<Offset> points) {
    if (points.length < 2) return null;
    final even = _evenlySpaced(points);
    if (even.isEmpty) return null;

    final bounds = _boundsOf(even);
    final diagonal = bounds.size.bottomRight(.zero).distance;
    if (bounds.longestSide < _minSize) return null;

    final template = recognizeUnistroke(even);
    final name = (template?.score ?? 0) < _minScore ? null : template!.name;
    if (name == DefaultUnistrokeNames.line) {
      return (points: [points.first, points.last], isLine: true);
    }

    final isClosed = (even.last - even.first).distance < diagonal * 0.2;
    if (!isClosed) return null;

    final ellipse = _fitEllipse(even, bounds);
    if (ellipse != null) return (points: ellipse, isLine: false);

    final corners = _findCorners(even, diagonal * 0.08);
    final polygon = switch (corners.length) {
      3 => corners,
      4 => _straightenRectangle(corners),
      5 when name == DefaultUnistrokeNames.star => corners,
      _ => null,
    };
    if (polygon == null) return null;
    final closed = [...polygon, polygon.first];

    final error = even.map((point) => _distanceToPath(point, closed)).average;
    if (error > diagonal * 0.03) return null;
    return (points: closed, isLine: false);
  }

  /// Returns points at equal distances along [points], so that the result
  /// doesn't depend on how fast each part was drawn.
  static List<Offset> _evenlySpaced(List<Offset> points, [int count = 128]) {
    var length = 0.0;
    for (int i = 1; i < points.length; ++i) {
      length += (points[i] - points[i - 1]).distance;
    }
    final spacing = length / (count - 1);
    if (spacing <= 0) return [];

    final result = [points.first];
    var travelled = 0.0;
    for (int i = 1; i < points.length; ++i) {
      final distance = (points[i] - points[i - 1]).distance;
      while (result.length < count - 1 &&
          result.length * spacing <= travelled + distance) {
        final t = (result.length * spacing - travelled) / distance;
        result.add(Offset.lerp(points[i - 1], points[i], t)!);
      }
      travelled += distance;
    }
    return result..add(points.last);
  }

  static Rect _boundsOf(List<Offset> points) => points.fold(
    points.first & .zero,
    (rect, point) => rect.expandToInclude(point & .zero),
  );

  static List<Offset>? _fitEllipse(List<Offset> points, Rect bounds) {
    var radiusX = bounds.width / 2, radiusY = bounds.height / 2;
    if (radiusX < radiusY * 0.2 || radiusY < radiusX * 0.2) return null;

    final error = points.map((point) {
      final offset = point - bounds.center;
      return (Offset(offset.dx / radiusX, offset.dy / radiusY).distance - 1)
          .abs();
    }).average;
    if (error > 0.08) return null;

    if (max(radiusX, radiusY) < min(radiusX, radiusY) * 1.2) {
      radiusX = radiusY = (radiusX + radiusY) / 2;
    }
    const numPoints = 72;
    return [
      for (int i = 0; i <= numPoints; ++i)
        bounds.center +
            Offset(
              radiusX * cos(i % numPoints / numPoints * 2 * pi),
              radiusY * sin(i % numPoints / numPoints * 2 * pi),
            ),
    ];
  }

  /// Returns the corners of a closed stroke.
  static List<Offset> _findCorners(List<Offset> points, double tolerance) {
    // The furthest point from the center is always a corner
    final center = points.reduce((a, b) => a + b) / points.length.toDouble();
    var start = 0;
    for (int i = 1; i < points.length; ++i) {
      if ((points[i] - center).distance > (points[start] - center).distance) {
        start = i;
      }
    }
    final loop = [...points.skip(start), ...points.take(start + 1)];
    return _simplify(loop, tolerance)..removeLast();
  }

  /// The Ramer–Douglas–Peucker algorithm.
  static List<Offset> _simplify(List<Offset> points, double tolerance) {
    if (points.length < 3) return [...points];
    var furthest = 0;
    var furthestDistance = 0.0;
    for (int i = 1; i < points.length - 1; ++i) {
      final distance = _distanceToSegment(points[i], points.first, points.last);
      if (distance > furthestDistance) {
        furthest = i;
        furthestDistance = distance;
      }
    }
    if (furthestDistance <= tolerance) return [points.first, points.last];
    return [
      ..._simplify(points.sublist(0, furthest + 1), tolerance)..removeLast(),
      ..._simplify(points.sublist(furthest), tolerance),
    ];
  }

  /// Makes the corners right angles if they're all close enough.
  static List<Offset> _straightenRectangle(List<Offset> corners) {
    for (int i = 0; i < 4; ++i) {
      final a = corners[(i + 3) % 4] - corners[i];
      final b = corners[(i + 1) % 4] - corners[i];
      final cosine = (a.dx * b.dx + a.dy * b.dy) / (a.distance * b.distance);
      if (cosine.abs() > sin(15 * pi / 180)) return corners;
    }

    // Opposite sides point in opposite directions
    final side = (corners[1] - corners[0]) + (corners[2] - corners[3]);
    final nextSide = (corners[2] - corners[1]) + (corners[3] - corners[0]);
    var angle = side.direction;
    final nearestAxis = (angle / (pi / 2)).round() * (pi / 2);
    if ((angle - nearestAxis).abs() < 10 * pi / 180) angle = nearestAxis;

    final center = corners.reduce((a, b) => a + b) / 4;
    final halfSide = Offset.fromDirection(angle, side.distance / 4);
    var halfNextSide = Offset.fromDirection(
      angle + pi / 2,
      nextSide.distance / 4,
    );
    if (side.dx * nextSide.dy < side.dy * nextSide.dx) {
      halfNextSide = -halfNextSide;
    }
    return [
      center - halfSide - halfNextSide,
      center + halfSide - halfNextSide,
      center + halfSide + halfNextSide,
      center - halfSide + halfNextSide,
    ];
  }

  static double _distanceToPath(Offset point, List<Offset> path) => [
    for (int i = 1; i < path.length; ++i)
      _distanceToSegment(point, path[i - 1], path[i]),
  ].min;

  static double _distanceToSegment(Offset point, Offset start, Offset end) {
    final segment = end - start;
    if (segment.distanceSquared == 0) return (point - start).distance;
    final offset = point - start;
    final t =
        (offset.dx * segment.dx + offset.dy * segment.dy) /
        segment.distanceSquared;
    return (offset - segment * t.clamp(0, 1)).distance;
  }
}
