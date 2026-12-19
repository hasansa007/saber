import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:saber/components/toolbar/color_bar.dart';
import 'package:saber/components/toolbar/color_option.dart';
import 'package:saber/components/toolbar/palette_tools.dart';
import 'package:saber/components/toolbar/size_picker.dart';
import 'package:saber/data/extensions/color_extensions.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/data/tools/_tool.dart';
import 'package:saber/data/tools/pen.dart';

/// A compact palette that opens at the pencil tip when the pencil is squeezed.
class PencilPalette extends StatelessWidget {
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

  static const _maxColors = 8;

  /// The pinned and recent colors, topped up with the presets.
  @visibleForTesting
  static List<Color> get colors => {
    for (final colorString in [
      ...stows.pinnedColors.value,
      ...stows.recentColorsPositioned.value,
    ])
      Color(int.parse(colorString)),
    for (final preset in ColorBar.colorPresets) Color(preset.color.toARGB32()),
  }.take(_maxColors).toList();

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.of(context);
    final invert =
        stows.editorAutoInvert.value && Theme.brightnessOf(context) == .dark;

    final currentTool = this.currentTool;
    final pen = currentTool is Pen ? currentTool : null;

    return CustomSingleChildLayout(
      delegate: _PencilPaletteLayout(location),
      child: TapRegion(
        onTapOutside: (_) => close(),
        child: Material(
          color: colorScheme.surfaceContainer,
          elevation: 8,
          borderRadius: const .all(.circular(24)),
          child: Padding(
            padding: const .all(8),
            child: Column(
              mainAxisSize: .min,
              spacing: 8,
              children: [
                PaletteTools(
                  currentTool: currentTool,
                  setTool: setTool,
                  undo: undo,
                  isUndoPossible: isUndoPossible,
                  redo: redo,
                  isRedoPossible: isRedoPossible,
                ),
                if (pen != null) ...[
                  Row(
                    mainAxisSize: .min,
                    children: [
                      for (final color in colors)
                        ColorOption(
                          isSelected:
                              pen.color.withAlpha(255).toARGB32() ==
                              color.toARGB32(),
                          onTap: () => setColor(color),
                          tooltip: ColorBar.findColorName(color),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: color.withInversion(invert),
                              shape: .circle,
                              border: Border.all(
                                color: colorScheme.onSurface.withValues(
                                  alpha: 0.2,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  SizePicker(axis: .horizontal, pen: pen),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Centers the palette above the pencil tip, keeping it on screen.
class _PencilPaletteLayout extends SingleChildLayoutDelegate {
  const new(this.location);

  final Offset location;

  static const _margin = 8.0;
  static const _gap = 24.0;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.loosen().deflate(const .all(_margin));

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final fitsAbove = location.dy - _gap - childSize.height >= _margin;
    return Offset(
      _clamp(location.dx - childSize.width / 2, size.width - childSize.width),
      _clamp(
        fitsAbove ? location.dy - _gap - childSize.height : location.dy + _gap,
        size.height - childSize.height,
      ),
    );
  }

  static double _clamp(double value, double available) =>
      value.clamp(_margin, max(_margin, available - _margin));

  @override
  bool shouldRelayout(_PencilPaletteLayout oldDelegate) =>
      oldDelegate.location != location;
}
