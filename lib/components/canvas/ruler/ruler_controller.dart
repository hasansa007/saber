import 'dart:math';

import 'package:material_ui/material_ui.dart';

enum RulerType { ruler, protractor }

/// The edge of a ruler or protractor that a stroke is drawn along.
enum _RulerEdge { top, bottom, arc }

/// The position of the ruler or protractor on the screen,
/// and the guide that strokes follow when drawn along its edges.
class RulerController extends ChangeNotifier {
  static const rulerSize = Size(640, 88);
  static const protractorRadius = 230.0;

  /// How close to an edge a stroke needs to start to follow it.
  static const _edgeDistance = 24.0;

  /// The ruler that's shown, or null if it's hidden.
  RulerType? get type => _type;
  RulerType? _type;
  set type(RulerType? type) {
    if (_type == type) return;
    _type = type;
    endStroke();
    notifyListeners();
  }

  /// The middle of the ruler, or of the protractor's straight edge,
  /// in the overlay's coordinates. Null until it's first laid out.
  Offset? get center => _center;
  Offset? _center;

  /// The clockwise rotation in radians. Always a whole number of degrees.
  double get rotation => _rotation;
  var _rotation = 0.0;

  /// The counterclockwise angle in degrees, as used in math.
  int get degrees {
    final degrees = (-_rotation * 180 / pi).round();
    return degrees % (_type == .protractor ? 360 : 180);
  }

  var _bounds = Size.zero;

  /// Finds the overlay, to convert to and from global positions.
  RenderBox? Function()? findRenderBox;

  void layOut(Size bounds) {
    if (_bounds == bounds) return;
    _bounds = bounds;
    _center = _clamp(_center ?? bounds.center(.zero));
  }

  Offset _clamp(Offset center) => Offset(
    center.dx.clamp(0, _bounds.width),
    center.dy.clamp(0, _bounds.height),
  );

  var _startCenter = Offset.zero;
  var _startFocalPoint = Offset.zero;
  var _startRotation = 0.0;

  void onMoveStart(Offset focalPoint) {
    _startCenter = _center ?? focalPoint;
    _startFocalPoint = focalPoint;
    _startRotation = _rotation;
  }

  /// [rotation] is the change since [onMoveStart].
  void onMoveUpdate(Offset focalPoint, double rotation) {
    _rotation = _snapRotation(_startRotation + rotation);
    _center = _clamp(
      focalPoint +
          _rotate(_startCenter - _startFocalPoint, _rotation - _startRotation),
    );
    notifyListeners();
  }

  /// Rounds to whole degrees, and sticks to multiples of 45 degrees.
  static double _snapRotation(double radians) {
    final degrees = radians * 180 / pi;
    final nearest45 = (degrees / 45).round() * 45;
    final snapped = (degrees - nearest45).abs() < 2.5
        ? nearest45
        : degrees.round();
    return snapped * pi / 180;
  }

  static Offset _rotate(Offset offset, double radians) =>
      Offset.fromDirection(offset.direction + radians, offset.distance);

  /// Converts to the ruler's own coordinates, where [center] is the origin
  /// and the ruler isn't rotated.
  Offset? _toRuler(Offset globalPosition) {
    final center = _center;
    final renderBox = findRenderBox?.call();
    if (center == null || renderBox == null) return null;
    return _rotate(renderBox.globalToLocal(globalPosition) - center, -rotation);
  }

  /// [position] is in the ruler's own coordinates.
  static bool hitTest(RulerType type, Offset position) => switch (type) {
    .ruler =>
      position.dx.abs() <= rulerSize.width / 2 &&
          position.dy.abs() <= rulerSize.height / 2,
    .protractor => position.dy <= 0 && position.distance <= protractorRadius,
  };

  bool contains(Offset globalPosition) {
    final type = _type;
    if (type == null) return false;
    final position = _toRuler(globalPosition);
    return position != null && hitTest(type, position);
  }

  _RulerEdge? _edge;
  var _edgeOffset = 0.0;

  /// Whether the current stroke is following an edge.
  bool get isGuiding => _edge != null;

  /// Starts following the nearest edge if [globalPosition] is close to one.
  ///
  /// The stroke is [strokeWidth] wide on the screen,
  /// and is drawn beside the edge instead of under it.
  void startStroke(Offset globalPosition, double strokeWidth) {
    _edge = _findEdge(globalPosition);
    _edgeOffset = strokeWidth / 2;
  }

  void endStroke() => _edge = null;

  _RulerEdge? _findEdge(Offset globalPosition) {
    final type = _type;
    if (type == null) return null;
    final position = _toRuler(globalPosition);
    if (position == null) return null;

    switch (type) {
      case .ruler:
        if (position.dx.abs() > rulerSize.width / 2 + _edgeDistance) {
          return null;
        }
        if (position.dy.abs() > rulerSize.height / 2 + _edgeDistance) {
          return null;
        }
        return position.dy < 0 ? .top : .bottom;
      case .protractor:
        final isNearArc =
            (position.distance - protractorRadius).abs() <= _edgeDistance;
        final isNearBottom =
            position.dy.abs() <= _edgeDistance &&
            position.dx.abs() <= protractorRadius + _edgeDistance;
        if (isNearBottom && !(isNearArc && position.dy < -_edgeOffset)) {
          return .bottom;
        }
        return isNearArc && position.dy <= 0 ? .arc : null;
    }
  }

  /// Moves [globalPosition] onto the edge that the stroke is following, if any.
  Offset guide(Offset globalPosition) {
    final edge = _edge;
    if (edge == null) return globalPosition;
    final position = _toRuler(globalPosition);
    if (position == null) return globalPosition;

    final bottom = _type == .ruler ? rulerSize.height / 2 : 0.0;
    final Offset guided;
    switch (edge) {
      case .top:
        guided = Offset(position.dx, -rulerSize.height / 2 - _edgeOffset);
      case .bottom:
        guided = Offset(position.dx, bottom + _edgeOffset);
      case .arc:
        // Stop at the ends of the arc
        final direction = position.dy <= 0
            ? position.direction
            : (position.dx < 0 ? -pi : 0.0);
        guided = Offset.fromDirection(
          direction,
          protractorRadius + _edgeOffset,
        );
    }
    return findRenderBox!()!.localToGlobal(
      _rotate(guided, rotation) + _center!,
    );
  }
}
