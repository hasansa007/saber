import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/theming/adaptive_icon.dart';
import 'package:saber/components/theming/uni_icon.dart';
import 'package:saber/components/toolbar/toolbar_button.dart';
import 'package:saber/data/tools/_tool.dart';
import 'package:saber/data/tools/eraser.dart';
import 'package:saber/data/tools/highlighter.dart';
import 'package:saber/data/tools/laser_pointer.dart';
import 'package:saber/data/tools/pen.dart';
import 'package:saber/data/tools/pencil.dart';
import 'package:saber/data/tools/select.dart';
import 'package:saber/i18n/strings.g.dart';

/// The row of undo, redo, and drawing tools shared by the palettes.
class PaletteTools extends StatelessWidget {
  const new({
    super.key,
    this.showLaserPointer = false,
    required this.currentTool,
    required this.setTool,
    required this.undo,
    required this.isUndoPossible,
    required this.redo,
    required this.isRedoPossible,
  });

  final bool showLaserPointer;
  final Tool currentTool;
  final ValueChanged<Tool> setTool;
  final VoidCallback undo;
  final bool isUndoPossible;
  final VoidCallback redo;
  final bool isRedoPossible;

  static const _buttonPadding = EdgeInsets.symmetric(horizontal: 2);

  @override
  Widget build(BuildContext context) {
    return Row(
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
          child: const FaIcon(Highlighter.highlighterIcon, size: 16),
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
        if (showLaserPointer)
          ToolbarIconButton(
            tooltip: t.editor.pens.laserPointer,
            selected: currentTool == LaserPointer.currentLaserPointer,
            onPressed: () => setTool(LaserPointer.currentLaserPointer),
            padding: _buttonPadding,
            child: const Icon(Symbols.stylus_laser_pointer),
          ),
      ],
    );
  }
}
