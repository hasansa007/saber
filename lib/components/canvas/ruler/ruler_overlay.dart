import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/ruler/ruler_controller.dart';

/// Shows the ruler or protractor of [controller] over the canvas.
///
/// Fingers move and rotate it, and the Apple Pencil draws through it.
class RulerOverlay extends StatefulWidget {
  const new({
    super.key,
    required this.controller,
    required this.transformationController,
    required this.getPageScale,
  });

  final RulerController controller;
  final TransformationController transformationController;

  /// The size on screen of one unit of the page.
  final double Function(double overlayWidth) getPageScale;

  @override
  State<RulerOverlay> createState() => _RulerOverlayState();
}

class _RulerOverlayState extends State<RulerOverlay> {
  late final _repaint = Listenable.merge([
    widget.controller,
    widget.transformationController,
  ]);

  RenderBox? _findRenderBox() =>
      mounted ? context.findRenderObject() as RenderBox? : null;

  @override
  void initState() {
    super.initState();
    widget.controller.findRenderBox = _findRenderBox;
  }

  @override
  void dispose() {
    if (widget.controller.findRenderBox == _findRenderBox) {
      widget.controller.findRenderBox = null;
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        widget.controller.layOut(constraints.biggest);
        return RawGestureDetector(
          // Let the canvas have the events that aren't for the ruler
          behavior: HitTestBehavior.translucent,
          gestures: {
            _RulerGestureRecognizer:
                GestureRecognizerFactoryWithHandlers<_RulerGestureRecognizer>(
                  () => _RulerGestureRecognizer(widget.controller),
                  (recognizer) => recognizer
                    ..onStart = (details) {
                      widget.controller.onMoveStart(details.localFocalPoint);
                    }
                    ..onUpdate = (details) {
                      widget.controller.onMoveUpdate(
                        details.localFocalPoint,
                        details.rotation,
                      );
                    },
                ),
          },
          child: IgnorePointer(
            child: RepaintBoundary(
              child: ListenableBuilder(
                listenable: _repaint,
                builder: (context, child) => CustomPaint(
                  size: constraints.biggest,
                  painter: _RulerPainter(
                    type: widget.controller.type,
                    center: widget.controller.center!,
                    rotation: widget.controller.rotation,
                    degrees: widget.controller.degrees,
                    pageScale: widget.getPageScale(constraints.maxWidth),
                    background: colorScheme.surfaceContainerHigh,
                    foreground: colorScheme.onSurface,
                    textStyle: TextTheme.of(context).labelSmall!,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Claims every finger that touches the ruler, before the canvas can.
class _RulerGestureRecognizer extends ScaleGestureRecognizer {
  new(this.controller) : super(supportedDevices: {PointerDeviceKind.touch});

  final RulerController controller;

  @override
  bool isPointerAllowed(PointerDownEvent event) =>
      controller.contains(event.position) && super.isPointerAllowed(event);

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    resolve(GestureDisposition.accepted);
  }
}

class _RulerPainter extends CustomPainter {
  const new({
    required this.type,
    required this.center,
    required this.rotation,
    required this.degrees,
    required this.pageScale,
    required this.background,
    required this.foreground,
    required this.textStyle,
  });

  final RulerType? type;
  final Offset center;
  final double rotation;
  final int degrees;
  final double pageScale;
  final Color background;
  final Color foreground;
  final TextStyle textStyle;

  /// The default page is 1000 units wide, and is printed on A4 (210 mm).
  static const _unitsPerMm = 1000 / 210;

  @override
  void paint(Canvas canvas, Size size) {
    final type = this.type;
    if (type == null) return;
    canvas.clipRect(Offset.zero & size);
    canvas.translate(center.dx, center.dy);
    canvas.rotate(rotation);

    final outline = switch (type) {
      .ruler =>
        Path()..addRect(
          Rect.fromCenter(
            center: .zero,
            width: RulerController.rulerSize.width,
            height: RulerController.rulerSize.height,
          ),
        ),
      .protractor =>
        Path()
          ..addArc(
            Rect.fromCircle(
              center: .zero,
              radius: RulerController.protractorRadius,
            ),
            pi,
            pi,
          )
          ..close(),
    };
    canvas.drawPath(
      outline,
      Paint()..color = background.withValues(alpha: 0.8),
    );
    canvas.drawPath(
      outline,
      Paint()
        ..color = foreground.withValues(alpha: 0.5)
        ..style = .stroke,
    );

    switch (type) {
      case .ruler:
        _paintRuler(canvas);
      case .protractor:
        _paintProtractor(canvas);
    }
  }

  Paint get _tickPaint => Paint()
    ..color = foreground.withValues(alpha: 0.8)
    ..strokeWidth = 1;

  void _paintRuler(Canvas canvas) {
    final tickPaint = _tickPaint;
    const size = RulerController.rulerSize;
    const padding = 12.0;
    final mm = _unitsPerMm * pageScale;
    final cmPerLabel = [
      1,
      2,
      5,
      10,
      20,
    ].firstWhere((cm) => cm * 10 * mm >= 24, orElse: () => 50);

    for (int i = 0; i * mm <= size.width - padding * 2; ++i) {
      final isCm = i % 10 == 0;
      final isHalfCm = i % 5 == 0;
      if (!isCm && (isHalfCm ? mm * 5 : mm) < 4) continue;

      final x = -size.width / 2 + padding + i * mm;
      final length = isCm ? 16.0 : (isHalfCm ? 11.0 : 7.0);
      for (final side in const [-1, 1]) {
        final edge = side * size.height / 2;
        canvas.drawLine(
          Offset(x, edge),
          Offset(x, edge - side * length),
          tickPaint,
        );
      }
      if (i % (cmPerLabel * 10) == 0) {
        _paintText(canvas, '${i ~/ 10}', Offset(x, -size.height / 2 + 23));
      }
    }

    _paintDegrees(canvas, const Offset(0, 8));
  }

  void _paintProtractor(Canvas canvas) {
    final tickPaint = _tickPaint;
    const radius = RulerController.protractorRadius;
    for (int degree = 0; degree <= 180; ++degree) {
      final direction = Offset.fromDirection(-degree * pi / 180);
      final length = degree % 10 == 0 ? 16.0 : (degree % 5 == 0 ? 11.0 : 7.0);
      canvas.drawLine(
        direction * radius,
        direction * (radius - length),
        tickPaint,
      );
      if (degree % 10 != 0 || degree == 0 || degree == 180) continue;

      canvas.drawLine(direction * 20, direction * (radius - 62), tickPaint);
      for (final (text, distance) in [
        ('$degree', radius - 26),
        ('${180 - degree}', radius - 46),
      ]) {
        canvas.save();
        canvas.translate(direction.dx * distance, direction.dy * distance);
        canvas.rotate((90 - degree) * pi / 180);
        _paintText(canvas, text, .zero);
        canvas.restore();
      }
    }
    // The center, to line up with the corner of an angle
    canvas.drawLine(.zero, const Offset(0, -16), tickPaint);
    canvas.drawLine(const Offset(-8, 0), const Offset(8, 0), tickPaint);

    _paintDegrees(canvas, const Offset(0, -64));
  }

  /// Paints the angle of the ruler, which is always upright.
  void _paintDegrees(Canvas canvas, Offset position) {
    canvas.save();
    canvas.translate(position.dx, position.dy);
    canvas.rotate(-rotation);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: .zero, width: 56, height: 26),
        const .circular(13),
      ),
      Paint()..color = background,
    );
    _paintText(canvas, '$degrees°', .zero, fontSize: 16);
    canvas.restore();
  }

  void _paintText(
    Canvas canvas,
    String text,
    Offset center, {
    double fontSize = 10,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: textStyle.copyWith(color: foreground, fontSize: fontSize),
      ),
      textDirection: .ltr,
    )..layout();
    painter.paint(canvas, center - painter.size.center(.zero));
    painter.dispose();
  }

  @override
  bool shouldRepaint(_RulerPainter oldDelegate) =>
      type != oldDelegate.type ||
      center != oldDelegate.center ||
      rotation != oldDelegate.rotation ||
      pageScale != oldDelegate.pageScale ||
      background != oldDelegate.background ||
      foreground != oldDelegate.foreground;
}
