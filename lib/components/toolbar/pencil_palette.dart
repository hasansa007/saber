import 'dart:math';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/theming/adaptive_icon.dart';
import 'package:saber/components/toolbar/color_bar.dart';
import 'package:saber/components/toolbar/palette_tools.dart';
import 'package:saber/components/toolbar/toolbar_button.dart';
import 'package:saber/data/extensions/color_extensions.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/data/tools/_tool.dart';
import 'package:saber/data/tools/pen.dart';
import 'package:saber/i18n/strings.g.dart';

/// Two arcs that open around the pencil tip when the pencil is squeezed:
/// the tools, and inside them the current pen's colors and sizes.
class PencilPalette extends StatefulWidget {
  const new({
    super.key,
    required this.location,
    required this.close,
    required this.currentTool,
    required this.setTool,
    required this.setColor,
    required this.undo,
    required this.isUndoPossible,
    required this.redo,
    required this.isRedoPossible,
    required this.textEditing,
    required this.toggleTextEditing,
    required this.pickPhoto,
  });

  /// The pencil tip, in the parent's coordinates.
  final Offset location;
  final VoidCallback close;

  final Tool currentTool;
  final ValueChanged<Tool> setTool;
  final ValueChanged<Color> setColor;

  final VoidCallback undo;
  final bool isUndoPossible;
  final VoidCallback redo;
  final bool isRedoPossible;

  final bool textEditing;
  final VoidCallback toggleTextEditing;
  final VoidCallback pickPhoto;

  static const _maxColors = 6;

  /// The pinned and recent colors, topped up with the presets.
  @visibleForTesting
  static List<Color> get colors => <int, Color>{
    for (final colorString in [
      ...stows.pinnedColors.value,
      ...stows.recentColorsPositioned.value,
    ])
      int.parse(colorString): Color(int.parse(colorString)),
    // A [MaterialColor] isn't equal to a [Color], so the presets are kept as is
    for (final preset in ColorBar.colorPresets)
      preset.color.toARGB32(): preset.color,
  }.values.take(_maxColors).toList();

  /// A thin, medium, and thick size for [pen].
  /// The closest one is replaced with the current size, so it's always shown.
  @visibleForTesting
  static List<double> sizesOf(Pen pen) {
    final steps = pen.sizeStepsBetweenMinAndMax;
    final sizes = [
      for (final fraction in const [1 / 12, 1 / 6, 5 / 12])
        pen.sizeMin + (steps * fraction).round() * pen.sizeStep,
    ];
    final current = pen.options.size;
    var closest = 0;
    for (var i = 1; i < sizes.length; ++i) {
      if ((sizes[i] - current).abs() < (sizes[closest] - current).abs()) {
        closest = i;
      }
    }
    sizes[closest] = current;
    return sizes;
  }

  @override
  State<PencilPalette> createState() => _PencilPaletteState();
}

class _PencilPaletteState extends State<PencilPalette> {
  static const _toolsArc = (radius: 152.0, thickness: 44.0);
  static const _optionsArc = (radius: 102.0, thickness: 40.0);

  static const _outerRadius = 174.0;

  /// How far the arcs' round ends go past the center of the arcs.
  static const _base = 22.0;
  static const _size = Size(_outerRadius * 2, _outerRadius + _base);

  static const _screenMargin = 8.0;
  static const _tipGap = 12.0;
  static const _sizeDotDiameters = [5.0, 10.0, 16.0];

  /// Spreads [children] along an arc, from left to right.
  List<Widget> _arc(
    double radius,
    List<Widget> children, {
    required bool opensUp,
  }) {
    const buttonSize = 40.0;
    final centerY = opensUp ? _outerRadius : _base;
    return [
      for (final (i, child) in children.indexed)
        Positioned(
          left:
              _outerRadius -
              radius * cos(pi * i / (children.length - 1)) -
              buttonSize / 2,
          top:
              centerY +
              radius *
                  sin(pi * i / (children.length - 1)) *
                  (opensUp ? -1 : 1) -
              buttonSize / 2,
          width: buttonSize,
          height: buttonSize,
          child: child,
        ),
    ];
  }

  List<Widget> _tools() => [
    PaletteTools.undoButton(widget.isUndoPossible ? widget.undo : null),
    ...PaletteTools.toolButtons(widget.currentTool, widget.setTool),
    ToolbarIconButton(
      tooltip: t.editor.toolbar.text,
      selected: widget.textEditing,
      onPressed: widget.toggleTextEditing,
      padding: .zero,
      child: const AdaptiveIcon(
        icon: Icons.text_fields,
        cupertinoIcon: CupertinoIcons.text_cursor,
      ),
    ),
    ToolbarIconButton(
      tooltip: t.editor.toolbar.photo,
      onPressed: widget.pickPhoto,
      padding: .zero,
      child: const AdaptiveIcon(
        icon: Icons.photo,
        cupertinoIcon: CupertinoIcons.photo,
      ),
    ),
    PaletteTools.redoButton(widget.isRedoPossible ? widget.redo : null),
  ];

  List<Widget> _colors(Pen pen, {required bool invert}) => [
    for (final color in PencilPalette.colors)
      _DotButton(
        key: ValueKey(color),
        tooltip: ColorBar.findColorName(color),
        isSelected: pen.color.withAlpha(255).toARGB32() == color.toARGB32(),
        onPressed: () => widget.setColor(color),
        diameter: 24,
        color: color.withInversion(invert),
      ),
  ];

  List<Widget> _sizes(Pen pen, Color color) => [
    for (final (i, size) in PencilPalette.sizesOf(pen).indexed)
      _DotButton(
        key: ValueKey(('size', i)),
        tooltip:
            '${t.editor.penOptions.size}: '
            '${size.toStringAsFixed(size == size.roundToDouble() ? 0 : 1)}',
        isSelected: size == pen.options.size,
        onPressed: () => setState(() => pen.options.size = size),
        diameter: _sizeDotDiameters[i],
        color: color,
      ),
  ];

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.of(context);
    final isDark = Theme.brightnessOf(context) == .dark;
    final invert = stows.editorAutoInvert.value && isDark;

    final currentTool = widget.currentTool;
    final pen = currentTool is Pen ? currentTool : null;

    return LayoutBuilder(
      builder: (context, constraints) {
        final location = widget.location;
        final opensUp = location.dy - _tipGap - _size.height >= _screenMargin;
        final left = _clamp(
          location.dx - _size.width / 2,
          constraints.maxWidth - _size.width,
        );
        final top = _clamp(
          opensUp
              ? location.dy - _tipGap - _size.height
              : location.dy + _tipGap,
          constraints.maxHeight - _size.height,
        );

        return Stack(
          children: [
            // Touching the canvas closes the palette without drawing on it
            const Positioned.fill(child: Listener(behavior: .opaque)),
            Positioned(
              left: left,
              top: top,
              width: _size.width,
              height: _size.height,
              child: TapRegion(
                onTapOutside: (_) => widget.close(),
                child: TweenAnimationBuilder(
                  tween: Tween(begin: 0.0, end: 1.0),
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 180),
                  curve: Curves.easeOutCubic,
                  builder: (context, progress, child) => Opacity(
                    opacity: progress,
                    child: Transform.scale(
                      scale: 0.7 + 0.3 * progress,
                      alignment: opensUp ? .bottomCenter : .topCenter,
                      child: child,
                    ),
                  ),
                  child: CustomPaint(
                    painter: _ArcsPainter(
                      arcs: [_toolsArc, if (pen != null) _optionsArc],
                      base: _base,
                      opensUp: opensUp,
                      // shadows can't be seen on a dark page
                      color: isDark
                          ? colorScheme.surfaceContainerHighest
                          : colorScheme.surfaceContainer,
                      borderColor: isDark ? colorScheme.outline : null,
                    ),
                    child: Material(
                      type: .transparency,
                      child: Stack(
                        children: [
                          ..._arc(_toolsArc.radius, _tools(), opensUp: opensUp),
                          if (pen != null)
                            ..._arc(_optionsArc.radius, [
                              ..._colors(pen, invert: invert),
                              ..._sizes(pen, colorScheme.onSurface),
                            ], opensUp: opensUp),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  static double _clamp(double value, double available) =>
      value.clamp(_screenMargin, max(_screenMargin, available - _screenMargin));
}

/// A round button that shows a color or a size.
class _DotButton extends StatelessWidget {
  const new({
    super.key,
    required this.tooltip,
    required this.isSelected,
    required this.onPressed,
    required this.diameter,
    required this.color,
  });

  final String? tooltip;
  final bool isSelected;
  final VoidCallback onPressed;
  final double diameter;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.of(context);
    return Semantics(
      selected: isSelected,
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        padding: .zero,
        style: const ButtonStyle(tapTargetSize: .shrinkWrap),
        icon: Container(
          width: diameter + 8,
          height: diameter + 8,
          // plus the 2px border
          padding: const .all(2),
          decoration: BoxDecoration(
            shape: .circle,
            border: Border.all(
              color: isSelected ? colorScheme.primary : Colors.transparent,
              width: 2,
              strokeAlign: BorderSide.strokeAlignInside,
            ),
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: color,
              shape: .circle,
              border: Border.all(
                color: colorScheme.onSurface.withValues(alpha: 0.2),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

typedef _Arc = ({double radius, double thickness});

/// Paints half-circle arcs with round ends.
class _ArcsPainter extends CustomPainter {
  const new({
    required this.arcs,
    required this.base,
    required this.opensUp,
    required this.color,
    required this.borderColor,
  });

  /// From the outermost to the innermost.
  final List<_Arc> arcs;
  final double base;
  final bool opensUp;
  final Color color;
  final Color? borderColor;

  Path _path(double outerRadius, double innerRadius, Size size) {
    final capRadius = Radius.circular((outerRadius - innerRadius) / 2);
    final path = Path()
      ..moveTo(-outerRadius, 0)
      ..arcToPoint(Offset(outerRadius, 0), radius: .circular(outerRadius))
      ..arcToPoint(Offset(innerRadius, 0), radius: capRadius)
      ..arcToPoint(
        Offset(-innerRadius, 0),
        radius: .circular(innerRadius),
        clockwise: false,
      )
      ..arcToPoint(Offset(-outerRadius, 0), radius: capRadius)
      ..close();
    return path.transform(
      (Matrix4.translationValues(
        size.width / 2,
        opensUp ? size.height - base : base,
        0,
      )..scaleByDouble(1, opensUp ? 1 : -1, 1, 1)).storage,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    for (final (:radius, :thickness) in arcs) {
      final path = _path(radius + thickness / 2, radius - thickness / 2, size);
      canvas.drawShadow(path, Colors.black, 6, false);
      canvas.drawPath(path, paint);
      if (borderColor case final borderColor?) {
        canvas.drawPath(
          path,
          Paint()
            ..color = borderColor
            ..style = .stroke,
        );
      }
    }
  }

  /// Includes the gap between the arcs, so that narrowly missing a button
  /// doesn't draw on the page.
  @override
  bool hitTest(Offset position) => _path(
    arcs.first.radius + arcs.first.thickness / 2,
    arcs.last.radius - arcs.last.thickness / 2,
    _PencilPaletteState._size,
  ).contains(position);

  @override
  bool shouldRepaint(_ArcsPainter oldDelegate) =>
      oldDelegate.arcs.length != arcs.length ||
      oldDelegate.opensUp != opensUp ||
      oldDelegate.color != color ||
      oldDelegate.borderColor != borderColor;
}
