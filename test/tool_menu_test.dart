import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/_stroke.dart';
import 'package:saber/components/toolbar/pen_modal.dart';
import 'package:saber/components/toolbar/selection_bar.dart';
import 'package:saber/components/toolbar/tool_menu.dart';
import 'package:saber/components/toolbar/toolbar.dart';
import 'package:saber/data/apple_pencil_gesture_dispatcher.dart';
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/data/tools/eraser.dart';
import 'package:saber/data/tools/pen.dart';
import 'package:saber/data/tools/select.dart';
import 'package:saber/i18n/strings.g.dart';
import 'package:saber/pages/editor/editor.dart';

import 'utils/test_mock_channel_handlers.dart';

void main() {
  group('Tool menu', () {
    setUp(() {
      FlavorConfig.setup();
      FileManager.documentsDirectory =
          '$tmpDir/tool_menu_test/${FileManager.appRootDirectoryPrefix}';
    });

    final menu = find.byType(ToolMenu);
    Finder inMenu(Finder finder) => find.descendant(of: menu, matching: finder);

    testWidgets('replaces the toolbar while open', (tester) async {
      final editor = await tester._pumpEditor();
      final toolbar = find.byType(Toolbar);
      final toolbarEraser = find.descendant(
        of: toolbar,
        matching: find.byTooltip(t.editor.toolbar.toggleEraser),
      );
      final rect = tester.getRect(toolbar);
      expect(toolbarEraser.hitTestable(), findsOneWidget);

      await tester._toggleMenu(editor, const Offset(400, 300));
      expect(menu, findsOneWidget);
      expect(toolbarEraser.hitTestable(), findsNothing);
      expect(tester.getRect(toolbar), rect, reason: 'The page must not move');

      await tester._toggleMenu(editor);
      expect(menu, findsNothing);
      expect(toolbarEraser.hitTestable(), findsOneWidget);
    });

    testWidgets('stays on screen with every button in reach', (tester) async {
      final editor = await tester._pumpEditor();
      editor.currentTool = Pen.currentPen;
      final screen = tester.getRect(find.byType(Editor));
      for (final location in [
        null,
        screen.topLeft,
        screen.topRight,
        screen.bottomLeft,
        screen.bottomRight,
      ]) {
        await tester._toggleMenu(editor, location);
        final rect = tester.getRect(inMenu(find.byType(TapRegion)));
        expect(screen.intersect(rect), rect);
        expect(
          inMenu(find.byType(IconButton)).hitTestable(),
          // tools, colors, and sizes
          findsNWidgets(8 + 6 + 3),
        );
        await tester._toggleMenu(editor);
      }
    });

    testWidgets('changes the tool, color, and size', (tester) async {
      final editor = await tester._pumpEditor();
      final pen = Pen.currentPen;
      editor.currentTool = pen;
      final (previousColor, previousSize) = (pen.color, pen.options.size);
      addTearDown(() {
        pen.color = previousColor;
        pen.options.size = previousSize;
      });
      await tester._toggleMenu(editor);

      final eraser = inMenu(find.byTooltip(t.editor.toolbar.toggleEraser));
      await tester.tap(eraser);
      await tester.pump();
      expect(editor.currentTool, isA<Eraser>());
      await tester.tap(eraser);
      await tester.pump();
      expect(editor.currentTool, pen);

      final color = ToolMenu.colors[2];
      await tester.tap(find.byKey(ValueKey(color)));
      await tester.pump();
      expect(pen.color.toARGB32(), color.toARGB32());

      final size = ToolMenu.sizesOf(pen).last;
      expect(size, isNot(previousSize));
      await tester.tap(find.byKey(const ValueKey(('size', 2))));
      await tester.pump();
      expect(pen.options.size, size);
    });

    testWidgets('duplicates and deletes the selection', (tester) async {
      final editor = await tester._pumpEditor();
      final page = editor.coreInfo.pages.first;

      final select = Select.currentSelect;
      addTearDown(select.unselect);
      editor.currentTool = select;
      final duplicate = inMenu(find.byTooltip(t.editor.selectionBar.duplicate));
      final delete = inMenu(find.byTooltip(t.editor.selectionBar.delete));

      await tester._toggleMenu(editor);
      expect(duplicate, findsNothing, reason: 'Nothing is selected yet');
      await tester._toggleMenu(editor);

      final stroke = editor._selectNewStroke();
      await tester._toggleMenu(editor);
      await tester.tap(duplicate);
      await tester.pump();
      expect(page.strokes, hasLength(2));

      // the duplicate is now selected
      await tester.tap(delete);
      await tester.pump();
      expect(page.strokes, [stroke]);
      expect(delete, findsNothing);
      expect(menu, findsOneWidget);
    });

    testWidgets('only offers to delete what is still there', (tester) async {
      final editor = await tester._pumpEditor();
      addTearDown(Select.currentSelect.unselect);
      editor.currentTool = Select.currentSelect;
      final deleteButtons = find
          .byTooltip(t.editor.selectionBar.delete)
          .hitTestable();

      Future<void> expectDeleteButtons(Matcher matcher, String reason) async {
        // in the toolbar, then in the menu
        await tester._toggleMenu(editor);
        expect(deleteButtons, matcher, reason: 'Menu: $reason');
        await tester._toggleMenu(editor);
        await tester.pumpAndSettle();
        expect(deleteButtons, matcher, reason: 'Toolbar: $reason');
      }

      await expectDeleteButtons(findsNothing, 'nothing was selected');

      editor._selectNewStroke();
      await expectDeleteButtons(findsOneWidget, 'a stroke is selected');

      editor.clearPage(0);
      await expectDeleteButtons(findsNothing, 'the page was cleared');

      editor._selectNewStroke();
      await tester.pumpWidget(const SizedBox());
      final otherNote = await tester._pumpEditor('/another-note');
      otherNote.currentTool = Select.currentSelect;
      await tester._toggleMenu(otherNote);
      expect(deleteButtons, findsNothing, reason: 'Selected in another note');
      await tester._toggleMenu(otherNote);
      await tester.pumpAndSettle();
      expect(deleteButtons, findsNothing, reason: 'Selected in another note');
    });

    testWidgets("closes the previous tool's options in the toolbar", (
      tester,
    ) async {
      final editor = await tester._pumpEditor();
      final select = Select.currentSelect;
      addTearDown(select.unselect);
      Finder inToolbar(Finder finder) =>
          find.descendant(of: find.byType(Toolbar), matching: finder);
      final penOptions = inToolbar(find.byType(PenModal)).hitTestable();
      final selectionOptions = inToolbar(find.byType(SelectionBar))
          .hitTestable();

      Future<void> chooseInMenu(String tooltip) async {
        await tester._toggleMenu(editor);
        await tester.tap(inMenu(find.byTooltip(tooltip)));
        await tester._toggleMenu(editor);
        await tester.pumpAndSettle();
      }

      await chooseInMenu(t.editor.toolbar.select);
      editor._selectNewStroke();
      await chooseInMenu(t.editor.toolbar.select);
      expect(selectionOptions, findsOneWidget);

      await chooseInMenu(Pen.currentPen.name);
      expect(selectionOptions, findsNothing);

      await tester.tap(inToolbar(find.byTooltip(Pen.currentPen.name)).first);
      await tester.pumpAndSettle();
      expect(penOptions, findsOneWidget);
      final pen = Pen.currentPen;
      addTearDown(() => Pen.currentPen = pen);
      await tester.tap(
        find.descendant(
          of: find.byType(PenModal),
          matching: find.byTooltip(t.editor.pens.ballpointPen),
        ),
      );
      await tester.pumpAndSettle();
      expect(Pen.currentPen, isNot(pen));
      expect(penOptions, findsOneWidget, reason: 'This is still a pen');

      await chooseInMenu(t.editor.pens.pencil);
      expect(penOptions, findsNothing);
    });

    testWidgets('touching the page only closes it', (tester) async {
      final editor = await tester._pumpEditor();
      editor.currentTool = Pen.currentPen;
      final strokes = editor.coreInfo.pages.first.strokes;

      Future<void> draw() async {
        final pencil = await tester.startGesture(
          const Offset(300, 400),
          kind: .stylus,
        );
        for (int i = 0; i < 10; ++i) {
          await pencil.moveBy(const Offset(5, 5));
        }
        await pencil.up();
        await tester.pump();
      }

      await tester._toggleMenu(editor, const Offset(400, 100));
      await draw();
      expect(menu, findsNothing);
      expect(strokes, isEmpty);

      await draw();
      expect(strokes, hasLength(1));
    });
  });

  testWidgets('Apple Pencil gestures include the location', (tester) async {
    final dispatcher = ApplePencilGestureDispatcher.instance;
    Future<void> squeeze(List<double>? location) =>
        tester.binding.defaultBinaryMessenger.handlePlatformMessage(
          'com.saber.apple_pencil_gestures',
          const StandardMethodCodec().encodeMethodCall(
            MethodCall('applePencilSqueeze', location),
          ),
          null,
        );

    await squeeze([12, 34]);
    expect(dispatcher.lastLocation, const Offset(12, 34));
    await squeeze(null);
    expect(dispatcher.lastLocation, isNull);
  });
}

extension on WidgetTester {
  Future<EditorState> _pumpEditor([String path = '/tool-menu-test']) async {
    await pumpWidget(MaterialApp(home: Editor(path: path)));
    await pump();
    final editorState = state<EditorState>(find.byType(Editor));
    addTearDown(editorState.cancelAutosaveAndMarkSaved);
    return editorState;
  }

  Future<void> _toggleMenu(EditorState editor, [Offset? location]) async {
    editor.toggleToolMenu(location);
    await pump();
    // the opening animation
    await pump(const Duration(milliseconds: 200));
  }
}

extension on EditorState {
  Stroke _selectNewStroke() {
    final page = coreInfo.pages.first;
    final stroke = Stroke(
      color: Colors.black,
      pressureEnabled: false,
      options: Pen.currentPen.options.copyWith(),
      pageIndex: 0,
      page: page,
      toolId: .fountainPen,
    )..addPoint(const Offset(10, 10));
    page.strokes.add(stroke);
    Select.currentSelect
      ..selectResult = SelectResult(
        pageIndex: 0,
        pageIndexStart: 0,
        strokes: [stroke],
        images: [],
        path: Path()..addRect(const Rect.fromLTWH(0, 0, 20, 20)),
      )
      ..doneSelecting = true;
    return stroke;
  }
}
