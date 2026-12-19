import 'dart:async';
import 'dart:ui';

import 'package:perfect_freehand/perfect_freehand.dart';
import 'package:saber/data/tools/pen.dart';

/// Replaces [Pen.currentStroke] with a clean shape
/// if the pen is held still at the end of it.
class ShapeSnapper {
  new({required this.onSnap});

  /// Called after [Pen.currentStroke] is replaced.
  final VoidCallback onSnap;

  static const holdDuration = Duration(milliseconds: 500);

  /// How far the pen can move and still count as held, in page units.
  static const _tolerance = 4.0;

  Timer? _timer;
  Offset? _heldAt;

  /// Where the line started, if the stroke snapped to a line.
  PointVector? _lineStart;

  /// Whether the current or last stroke snapped to a shape.
  bool get hasSnapped => _hasSnapped;
  var _hasSnapped = false;

  void onDragStart(Offset position) {
    cancel();
    _hasSnapped = false;
    _lineStart = null;
    _hold(position);
  }

  /// Returns whether the stroke has already snapped,
  /// in which case [position] shouldn't be added to it.
  bool onDragUpdate(Offset position) {
    if (_hasSnapped) {
      _moveLineEnd(position);
      return true;
    }
    final heldAt = _heldAt;
    if (heldAt == null || (position - heldAt).distance > _tolerance) {
      _hold(position);
    }
    return false;
  }

  void cancel() {
    _timer?.cancel();
    _timer = null;
    _heldAt = null;
  }

  void _hold(Offset position) {
    _heldAt = position;
    _timer?.cancel();
    _timer = Timer(holdDuration, _snap);
  }

  void _snap() {
    final snapped = Pen.currentStroke?.snapToShape();
    if (snapped == null) return;
    final (shape, :isLine) = snapped;
    _hasSnapped = true;
    _lineStart = isLine ? shape.firstPoint : null;
    Pen.currentStroke = shape;
    onSnap();
  }

  void _moveLineEnd(Offset position) {
    final start = _lineStart;
    if (start == null) return;
    Pen.currentStroke?.setLine(
      start,
      PointVector(position.dx, position.dy, start.pressure),
    );
  }
}
