import 'dart:math';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/theming/adaptive_icon.dart';
import 'package:saber/components/theming/uni_icon.dart';
import 'package:saber/components/toolbar/color_bar.dart';
import 'package:saber/components/toolbar/color_option.dart';
import 'package:saber/components/toolbar/size_picker.dart';
import 'package:saber/components/toolbar/toolbar_button.dart';
import 'package:saber/data/extensions/color_extensions.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/data/tools/_tool.dart';
import 'package:saber/data/tools/eraser.dart';
import 'package:saber/data/tools/highlighter.dart';
import 'package:saber/data/tools/pen.dart';
import 'package:saber/data/tools/pencil.dart';
import 'package:saber/data/tools/select.dart';
import 'package:saber/i18n/strings.g.dart';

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
  static const _buttonPadding = EdgeInsets.symmetric(horizontal: 2);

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
                Row(
                  mainAxisSize: .min,
                  children: [
                    ToolbarIconButton(
                      tooltip: t.editor.toolbar.undo,
                      enabled: isUndoPossible,
                      onPressed: undo,
                      padding: _buttonPadding,
                      child: const AdaptiveIcon(
                        icon: Icons.undo,
                        cupertinoIcon: CupertinoIcons.arrow_uturn_left,
                      ),
                    ),
                    ToolbarIconButton(
                      tooltip: t.editor.toolbar.redo,
                      enabled: isRedoPossible,
                      onPressed: redo,
                      padding: _buttonPadding,
                      child: const AdaptiveIcon(
                        icon: Icons.redo,
                        cupertinoIcon: CupertinoIcons.arrow_uturn_right,
                      ),
                    ),
                    const SizedBox(width: 12),
                    ToolbarIconButton(
                      tooltip: Pen.currentPen.name,
                      selected: currentTool == Pen.currentPen,
                      onPressed: () => setTool(Pen.currentPen),
                      padding: _buttonPadding,
                      child: UniIcon(Pen.currentPen.icon, size: 16),
                    ),
                    ToolbarIconButton(
                      tooltip: t.editor.pens.pencil,
                      selected: currentTool == Pencil.currentPencil,
                      onPressed: () => setTool(Pencil.currentPencil),
                      padding: _buttonPadding,
                      child: const FaIcon(Pencil.pencilIcon, size: 16),
                    ),
                    ToolbarIconButton(
                      tooltip: t.editor.pens.highlighter,
                      selected: currentTool == Highlighter.currentHighlighter,
                      onPressed: () => setTool(Highlighter.currentHighlighter),
                      padding: _buttonPadding,
                      child: const FaIcon(
                        Highlighter.highlighterIcon,
                        size: 16,
                      ),
                    ),
                    ToolbarIconButton(
                      tooltip: t.editor.toolbar.toggleEraser,
                      selected: currentTool is Eraser,
                      onPressed: () => setTool(Eraser()),
                      padding: _buttonPadding,
                      child: const FaIcon(FontAwesomeIcons.eraser, size: 16),
                    ),
                    ToolbarIconButton(
                      tooltip: t.editor.toolbar.select,
                      selected: currentTool is Select,
                      onPressed: () => setTool(Select.currentSelect),
                      padding: _buttonPadding,
                      child: const Icon(CupertinoIcons.lasso),
                    ),
                  ],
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
