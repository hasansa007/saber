import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/data/apple_pencil.dart';
import 'package:saber/data/extensions/color_extensions.dart';
import 'package:saber/data/tools/_tool.dart';
import 'package:saber/data/tools/eraser.dart';
import 'package:saber/data/tools/laser_pointer.dart';
import 'package:saber/data/tools/pen.dart';

/// Shows the size and color of [tool] under a hovering Apple Pencil.
/// Does nothing on other platforms.
class HoverPreview extends StatefulWidget {
  const new({
    super.key,
    required this.tool,
    required this.invert,
    required this.getPageScale,
    required this.child,
  });

  final Tool tool;
  final bool invert;

  /// The size on screen of one unit of the page at the given global position,
  /// or null if there's no page there.
  final double? Function(Offset globalPosition) getPageScale;

  final Widget child;

  @override
  State<HoverPreview> createState() => HoverPreviewState();
}

class HoverPreviewState extends State<HoverPreview> {
  final _hover = ValueNotifier<({Offset position, double scale})?>(null);

  @visibleForTesting
  bool get isVisible => _hover.value != null;

  void _onHover(PointerHoverEvent event) {
    if (event.kind != .stylus) return;
    final scale = widget.getPageScale(event.position);
    _hover.value = scale == null
        ? null
        : (position: event.localPosition, scale: scale);
  }

  void _hide() => _hover.value = null;

  @override
  Widget build(BuildContext context) {
    if (!ApplePencil.isSupported) return widget.child;

    return Stack(
      fit: .expand,
      children: [
        Listener(
          onPointerDown: (_) => _hide(),
          child: MouseRegion(
            onHover: _onHover,
            onExit: (_) => _hide(),
            child: widget.child,
          ),
        ),
        IgnorePointer(
          child: RepaintBoundary(
            child: CustomPaint(
              painter: _HoverPreviewPainter(
                hover: _hover,
                tool: widget.tool,
                invert: widget.invert,
                outlineColor: ColorScheme.of(context).onSurface,
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  void dispose() {
    _hover.dispose();
    super.dispose();
  }
}

class _HoverPreviewPainter extends CustomPainter {
  new({
    required this.hover,
    required this.tool,
    required this.invert,
    required this.outlineColor,
  }) : super(repaint: hover);

  final ValueListenable<({Offset position, double scale})?> hover;
  final Tool tool;
  final bool invert;
  final Color outlineColor;

  @override
  void paint(Canvas canvas, Size size) {
    final hover = this.hover.value;
    if (hover == null) return;
    canvas.clipRect(Offset.zero & size);

    switch (tool) {
      case final Pen pen:
        _drawTip(canvas, hover, pen.options.size, pen.color);
      case final LaserPointer laser:
        _drawTip(canvas, hover, laser.options.size, LaserPointer.outerColor);
      case final Eraser eraser:
        canvas.drawCircle(
          hover.position,
          eraser.size * hover.scale,
          Paint()
            ..color = outlineColor.withValues(alpha: 0.6)
            ..style = .stroke
            ..strokeWidth = 1.5,
        );
    }
  }

  void _drawTip(
    Canvas canvas,
    ({Offset position, double scale}) hover,
    double diameter,
    Color color,
  ) {
    canvas.drawCircle(
      hover.position,
      (diameter * hover.scale / 2).clamp(1, double.infinity),
      Paint()..color = color.withInversion(invert),
    );
  }

  @override
  bool shouldRepaint(_HoverPreviewPainter oldDelegate) =>
      // Tools are mutable, so their size or color might have changed
      hover.value != null ||
      tool != oldDelegate.tool ||
      invert != oldDelegate.invert ||
      outlineColor != oldDelegate.outlineColor;
}
