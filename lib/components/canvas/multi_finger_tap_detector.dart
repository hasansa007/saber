import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

/// Detects two-finger and three-finger taps,
/// without competing with the gestures of its [child].
class MultiFingerTapDetector extends StatefulWidget {
  const new({
    super.key,
    this.enabled = true,
    this.ignoreTouchAt,
    required this.onTwoFingerTap,
    required this.onThreeFingerTap,
    required this.child,
  });

  final bool enabled;

  /// Whether to ignore a finger that touches this global position.
  final bool Function(Offset globalPosition)? ignoreTouchAt;

  final VoidCallback onTwoFingerTap;
  final VoidCallback onThreeFingerTap;
  final Widget child;

  /// The longest time between the first finger down and the last finger up.
  static const maxDuration = Duration(milliseconds: 300);

  /// Touches this soon after a stylus event are likely to be the user's palm.
  static const palmRejectionDuration = Duration(milliseconds: 500);

  @override
  State<MultiFingerTapDetector> createState() => _MultiFingerTapDetectorState();
}

class _MultiFingerTapDetectorState extends State<MultiFingerTapDetector> {
  /// Where each finger that's currently down started.
  final _fingers = <int, Offset>{};
  var _maxFingers = 0;
  var _isTap = false;
  var _startTime = Duration.zero;
  Duration? _lastStylusTime;

  void _onPointerDown(PointerDownEvent event) {
    if (event.kind != .touch) return _onStylus(event);
    if (widget.ignoreTouchAt?.call(event.position) ?? false) return;

    if (_fingers.isEmpty) {
      _maxFingers = 0;
      _startTime = event.timeStamp;
      final lastStylusTime = _lastStylusTime;
      _isTap =
          lastStylusTime == null ||
          event.timeStamp - lastStylusTime >
              MultiFingerTapDetector.palmRejectionDuration;
    }
    _fingers[event.pointer] = event.position;
    if (_fingers.length > _maxFingers) _maxFingers = _fingers.length;
  }

  void _onPointerMove(PointerMoveEvent event) {
    if (event.kind != .touch) return _onStylus(event);

    final start = _fingers[event.pointer];
    if (start == null) return;
    if ((event.position - start).distance > kTouchSlop) _isTap = false;
  }

  void _onPointerUp(PointerUpEvent event) {
    if (event.kind != .touch) return _onStylus(event);

    if (_fingers.remove(event.pointer) == null || _fingers.isNotEmpty) return;
    if (!_isTap || !widget.enabled) return;
    if (event.timeStamp - _startTime > MultiFingerTapDetector.maxDuration) {
      return;
    }

    if (_maxFingers == 2) {
      widget.onTwoFingerTap();
    } else if (_maxFingers == 3) {
      widget.onThreeFingerTap();
    }
  }

  void _onPointerCancel(PointerCancelEvent event) {
    _fingers.remove(event.pointer);
    _isTap = false;
  }

  void _onStylus(PointerEvent event) {
    if (event.kind != .stylus && event.kind != .invertedStylus) return;
    _lastStylusTime = event.timeStamp;
    _isTap = false;
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: _onPointerDown,
      onPointerMove: _onPointerMove,
      onPointerUp: _onPointerUp,
      onPointerCancel: _onPointerCancel,
      child: widget.child,
    );
  }
}
