import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/toolbar/export_bar.dart';
import 'package:saber/components/toolbar/floating_palette.dart';
import 'package:saber/components/toolbar/toolbar_button.dart';
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/data/tools/eraser.dart';
import 'package:saber/data/tools/pen.dart';
import 'package:saber/i18n/strings.g.dart';
import 'package:saber/pages/editor/editor.dart';

import 'utils/test_mock_channel_handlers.dart';

void main() {
  group('Floating palette', () {
    setUp(() {
      FlavorConfig.setup();
      FileManager.documentsDirectory =
          '$tmpDir/floating_palette_test/'
          '${FileManager.appRootDirectoryPrefix}';
      stows.editorFloatingPalette.value = true;
      stows.floatingPaletteX.value = 0;
      stows.floatingPaletteY.value = 1;
    });
    tearDownAll(() => stows.editorFloatingPalette.value = false);

    testWidgets('is off by default', (tester) async {
      expect(stows.editorFloatingPalette.defaultValue, false);
      stows.editorFloatingPalette.value = false;
      await tester._pumpEditor();
      expect(find.byType(FloatingPalette), findsNothing);
      expect(find.byTooltip(t.editor.toolbar.togglePalette), findsNothing);
      expect(find.byTooltip(t.editor.toolbar.export), findsOneWidget);
    });

    testWidgets('replaces the toolbar and hides with the pen button', (
      tester,
    ) async {
      await tester._pumpEditor();
      expect(find.byType(FloatingPalette), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(FloatingPalette),
          matching: find.byType(ToolbarIconButton),
        ),
        findsNWidgets(find.byType(ToolbarIconButton).evaluate().length),
      );

      final penButton = find.byTooltip(t.editor.toolbar.togglePalette);
      await tester.tap(penButton);
      await tester.pump();
      expect(find.byType(FloatingPalette), findsNothing);
      await tester.tap(penButton);
      await tester.pump();
      expect(find.byType(FloatingPalette), findsOneWidget);
    });

    testWidgets('changes the tool', (tester) async {
      final state = await tester._pumpEditor();
      state.setTool(Pen.currentPen);
      await tester.pump();
      await tester.tap(find.byTooltip(t.editor.toolbar.toggleEraser));
      await tester.pump();
      expect(state.currentTool, isA<Eraser>());
    });

    testWidgets('can be dragged, stays on screen, and is remembered', (
      tester,
    ) async {
      final state = await tester._pumpEditor();
      state.setTool(Eraser());
      await tester.pump();
      final palette = find
          .descendant(
            of: find.byType(FloatingPalette),
            matching: find.byType(Material),
          )
          .first;
      final before = tester.getRect(palette);
      await tester.dragFrom(
        before.topCenter + const Offset(0, 10),
        const Offset(-50, -100),
      );
      await tester.pump();
      final after = tester.getRect(palette);
      expect(after.left, lessThan(before.left));
      expect(after.top, lessThan(before.top));
      expect(stows.floatingPaletteY.value, lessThan(1));

      await tester.dragFrom(
        after.topCenter + const Offset(0, 10),
        const Offset(-2000, -2000),
      );
      await tester.pump();
      final editor = tester.getRect(find.byType(Editor));
      final corner = tester.getRect(palette);
      expect(editor.intersect(corner), corner);
    });

    testWidgets('export still works from the app bar', (tester) async {
      await tester._pumpEditor();
      expect(tester.getSize(find.byType(ExportBar)).height, isNonZero);
      await tester.tap(find.byTooltip(t.editor.toolbar.export));
      await tester.pumpAndSettle();
      expect(find.text('PDF').hitTestable(), findsOneWidget);
    });

    testWidgets('narrow screens keep the toolbar', (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester._pumpEditor();
      expect(find.byType(FloatingPalette), findsNothing);
      expect(find.byTooltip(t.editor.toolbar.toggleEraser), findsOneWidget);
    });
  });
}

extension on WidgetTester {
  Future<EditorState> _pumpEditor() async {
    await pumpWidget(MaterialApp(home: Editor(path: '/floating-palette-test')));
    await pump();
    final editorState = state<EditorState>(find.byType(Editor));
    addTearDown(editorState.cancelAutosaveAndMarkSaved);
    return editorState;
  }
}
