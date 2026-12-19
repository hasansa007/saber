import 'package:material_ui/material_ui.dart';
import 'package:saber/components/toolbar/color_bar.dart';
import 'package:saber/components/toolbar/palette_tools.dart';
import 'package:saber/components/toolbar/pen_modal.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/data/tools/_tool.dart';
import 'package:saber/data/tools/pen.dart';

/// A draggable palette of drawing tools that floats over the canvas.
/// Used instead of the toolbar if [stows.editorFloatingPalette] is on.
class FloatingPalette extends StatefulWidget {
  const new({
    super.key,
    required this.currentTool,
    required this.setTool,
    required this.setColor,
    required this.undo,
    required this.isUndoPossible,
    required this.redo,
    required this.isRedoPossible,
  });

  final Tool currentTool;
  final ValueChanged<Tool> setTool;
  final ValueChanged<Color> setColor;
  final VoidCallback undo;
  final bool isUndoPossible;
  final VoidCallback redo;
  final bool isRedoPossible;

  static const _width = 420.0;
  static const _margin = 12.0;

  /// The toolbar is used on screens narrower than this,
  /// since the app bar can't fit the rest of the buttons.
  static const minScreenWidth = 600.0;

  @override
  State<FloatingPalette> createState() => _FloatingPaletteState();
}

class _FloatingPaletteState extends State<FloatingPalette> {
  final _paletteKey = GlobalKey();

  /// Where the palette is within the space it can move in, from (-1, -1) at
  /// the top left to (1, 1) at the bottom right, so it survives rotation.
  late var _alignment = Alignment(
    stows.floatingPaletteX.value,
    stows.floatingPaletteY.value,
  );

  void _onPanUpdate(DragUpdateDetails details, Size available) {
    final size = _paletteKey.currentContext?.size;
    if (size == null) return;
    final freeX = available.width - size.width;
    final freeY = available.height - size.height;
    setState(() {
      _alignment = Alignment(
        freeX <= 0
            ? _alignment.x
            : (_alignment.x + details.delta.dx * 2 / freeX).clamp(-1, 1),
        freeY <= 0
            ? _alignment.y
            : (_alignment.y + details.delta.dy * 2 / freeY).clamp(-1, 1),
      );
    });
  }

  void _onPanEnd(DragEndDetails _) {
    stows.floatingPaletteX.value = _alignment.x;
    stows.floatingPaletteY.value = _alignment.y;
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.of(context);
    final invert =
        stows.editorAutoInvert.value && Theme.brightnessOf(context) == .dark;

    final currentTool = widget.currentTool;
    final pen = currentTool is Pen ? currentTool : null;

    return SafeArea(
      minimum: const .all(FloatingPalette._margin),
      child: LayoutBuilder(
        builder: (context, constraints) => Align(
          alignment: _alignment,
          child: GestureDetector(
            key: _paletteKey,
            onPanUpdate: (details) =>
                _onPanUpdate(details, constraints.biggest),
            onPanEnd: _onPanEnd,
            child: Material(
              color: colorScheme.surfaceContainer,
              elevation: 6,
              borderRadius: const .all(.circular(24)),
              child: SizedBox(
                width: FloatingPalette._width,
                child: Padding(
                  padding: const .all(8),
                  child: Column(
                    mainAxisSize: .min,
                    children: [
                      Container(
                        width: 36,
                        height: 4,
                        margin: const .only(bottom: 8),
                        decoration: BoxDecoration(
                          color: colorScheme.onSurface.withValues(alpha: 0.3),
                          borderRadius: const .all(.circular(2)),
                        ),
                      ),
                      PaletteTools(
                        showLaserPointer: true,
                        currentTool: currentTool,
                        setTool: widget.setTool,
                        undo: widget.undo,
                        isUndoPossible: widget.isUndoPossible,
                        redo: widget.redo,
                        isRedoPossible: widget.isRedoPossible,
                      ),
                      if (pen != null) ...[
                        ColorBar(
                          axis: .horizontal,
                          setColor: widget.setColor,
                          currentColor: pen.color,
                          invert: invert,
                        ),
                        PenModal(
                          axis: .horizontal,
                          getTool: () => pen,
                          setTool: widget.setTool,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
