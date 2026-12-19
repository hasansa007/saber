import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/toolbar/color_bar.dart';
import 'package:saber/components/toolbar/pencil_palette.dart';
import 'package:saber/components/toolbar/toolbar.dart';
import 'package:saber/data/apple_pencil.dart';
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/data/tools/_tool.dart';
import 'package:saber/data/tools/eraser.dart';
import 'package:saber/data/tools/highlighter.dart';
import 'package:saber/data/tools/pen.dart';
import 'package:saber/i18n/strings.g.dart';
import 'package:saber/pages/editor/editor.dart';

import 'utils/test_mock_channel_handlers.dart';

void main() {
  group('Apple Pencil', () {
    final calls = <String>[];

    setUp(() {
      FlavorConfig.setup();
      FileManager.documentsDirectory =
          '$tmpDir/apple_pencil_test/'
          '${FileManager.appRootDirectoryPrefix}';
      calls.clear();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(ApplePencil.channel, (call) async {
            calls.add(call.method);
            return true;
          });
    });

    final iOS = TargetPlatformVariant.only(TargetPlatform.iOS);

    testWidgets('is only attached while the editor is open', (tester) async {
      await tester._pumpEditor();
      expect(calls, ['attach']);
      await tester.pumpWidget(const SizedBox());
      expect(calls, ['attach', 'detach']);
    }, variant: iOS);

    testWidgets('is not attached on other platforms', (tester) async {
      await tester._pumpEditor();
      expect(calls, isEmpty);
    }, variant: TargetPlatformVariant.all(excluding: {TargetPlatform.iOS}));

    testWidgets('double-tap toggles pen and eraser', (tester) async {
      final state = await tester._pumpEditor();
      state.setTool(Pen.currentPen);
      state.setTool(Eraser());
      await tester._pencil('tap');
      expect(state.currentTool, Pen.currentPen);
      await tester._pencil('tap');
      expect(state.currentTool, isA<Eraser>());
    }, variant: iOS);

    testWidgets('double-tap returns to the last used tool', (tester) async {
      final state = await tester._pumpEditor();
      final highlighter = Highlighter.currentHighlighter;
      state.setTool(Pen.currentPen);
      state.setTool(highlighter);
      await tester._pencil('tap');
      expect(state.currentTool, Pen.currentPen);
      await tester._pencil('tap');
      expect(state.currentTool, highlighter);
    }, variant: iOS);

    testWidgets('double-tap does nothing if turned off', (tester) async {
      final state = await tester._pumpEditor();
      state.setTool(Pen.currentPen);
      await tester._pencil('tap', isIgnored: true);
      expect(state.currentTool, Pen.currentPen);
    }, variant: iOS);

    testWidgets('squeeze toggles the palette', (tester) async {
      await tester._pumpEditor();
      await tester._pencil('squeeze', location: const Offset(400, 300));
      expect(find.byType(PencilPalette), findsOneWidget);
      expect(calls, ['attach', 'haptic']);
      await tester._pencil('squeeze');
      expect(find.byType(PencilPalette), findsNothing);
    }, variant: iOS);

    testWidgets('palette stays on screen', (tester) async {
      await tester._pumpEditor();
      final editor = tester.getRect(find.byType(Editor));
      for (final location in [
        editor.topLeft,
        editor.topRight,
        editor.bottomLeft,
        editor.bottomRight,
      ]) {
        await tester._pencil('squeeze', location: location);
        final palette = tester.getRect(
          find.descendant(
            of: find.byType(PencilPalette),
            matching: find.byType(TapRegion),
          ),
        );
        expect(editor.intersect(palette), palette);
        await tester._pencil('squeeze');
      }
    }, variant: iOS);

    testWidgets('palette changes the tool and color', (tester) async {
      final state = await tester._pumpEditor();
      state.setTool(Eraser());
      await tester._pencil('squeeze');

      Finder inPalette(Finder finder) =>
          find.descendant(of: find.byType(PencilPalette), matching: finder);

      final thickest = find.byKey(const ValueKey(('size', 2)));
      expect(thickest, findsNothing);
      await tester.tap(inPalette(find.byTooltip(Pen.currentPen.name)));
      await tester.pump();
      expect(state.currentTool, Pen.currentPen);

      final color = PencilPalette.colors[2];
      await tester.tap(find.byKey(ValueKey(color)));
      await tester.pump();
      expect(Pen.currentPen.color.toARGB32(), color.toARGB32());

      final previousSize = Pen.currentPen.options.size;
      addTearDown(() => Pen.currentPen.options.size = previousSize);
      final thickestSize = PencilPalette.sizesOf(Pen.currentPen).last;
      expect(thickestSize, isNot(previousSize));
      await tester.tap(thickest);
      await tester.pump();
      expect(Pen.currentPen.options.size, thickestSize);
      expect(find.byType(PencilPalette), findsOneWidget);
    }, variant: iOS);

    testWidgets('palette replaces the toolbar while open', (tester) async {
      final state = await tester._pumpEditor();
      state.setTool(Pen.currentPen);
      await tester.pump();
      final toolbar = find.byType(Toolbar);
      final toolbarEraser = find.descendant(
        of: toolbar,
        matching: find.byTooltip(t.editor.toolbar.toggleEraser),
      );
      double opacity() => tester
          .widget<FadeTransition>(
            find
                .ancestor(of: toolbar, matching: find.byType(FadeTransition))
                .first,
          )
          .opacity
          .value;
      final rect = tester.getRect(toolbar);
      expect(opacity(), 1);

      await tester._pencil('squeeze', location: const Offset(400, 300));
      await tester.pump(const Duration(milliseconds: 200));
      expect(opacity(), 0);
      expect(toolbarEraser.hitTestable(), findsNothing);
      expect(tester.getRect(toolbar), rect, reason: 'The page must not move');

      await tester._pencil('squeeze');
      await tester.pump(const Duration(milliseconds: 200));
      expect(opacity(), 1);
      expect(toolbarEraser.hitTestable(), findsOneWidget);
    }, variant: iOS);

    testWidgets('every palette button can be tapped', (tester) async {
      final state = await tester._pumpEditor();
      state.setTool(Pen.currentPen);
      // opens upwards, then downwards
      for (final location in const [Offset(400, 500), Offset(400, 80)]) {
        await tester._pencil('squeeze', location: location);
        await tester.pump(const Duration(milliseconds: 200));
        final buttons = find.descendant(
          of: find.byType(PencilPalette),
          matching: find.byType(IconButton),
        );
        expect(buttons, findsNWidgets(10 + 6 + 3));
        expect(buttons.hitTestable(), findsNWidgets(10 + 6 + 3));
        final thinnest = find.descendant(
          of: find.byKey(const ValueKey(('size', 0))),
          matching: find.byType(DecoratedBox),
        );
        expect(tester.getSize(thinnest.last), const Size.square(5));
        await tester._pencil('squeeze');
      }
    }, variant: iOS);

    test('palette always offers the current size', () {
      final pen = Pen.fountainPen();
      for (final size in [1.0, 4.0, 5.0, 17.0, 25.0]) {
        pen.options.size = size;
        final sizes = PencilPalette.sizesOf(pen);
        expect(sizes, contains(size));
        expect(sizes, [...sizes]..sort());
        expect(sizes.toSet(), hasLength(3));
      }
    });

    testWidgets('missing a button keeps the palette open', (tester) async {
      final state = await tester._pumpEditor();
      state.setTool(Pen.currentPen);
      await tester._pencil('squeeze', location: const Offset(400, 400));
      final palette = tester.getRect(
        find.descendant(
          of: find.byType(PencilPalette),
          matching: find.byType(TapRegion),
        ),
      );
      // between the two arcs
      await tester.tapAt(palette.bottomCenter - const Offset(0, 22 + 126));
      await tester.pump();
      expect(find.byType(PencilPalette), findsOneWidget);
      // in the middle, where the pencil is
      await tester.tapAt(palette.bottomCenter - const Offset(0, 22 + 40));
      await tester.pump();
      expect(find.byType(PencilPalette), findsNothing);
    }, variant: iOS);

    testWidgets('touching outside only closes the palette', (tester) async {
      final state = await tester._pumpEditor();
      state.setTool(Pen.currentPen);
      final strokes = state.coreInfo.pages.first.strokes;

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

      await tester._pencil('squeeze', location: const Offset(400, 100));
      await draw();
      expect(find.byType(PencilPalette), findsNothing);
      expect(strokes, isEmpty);

      await draw();
      expect(strokes, hasLength(1));
    }, variant: iOS);

    testWidgets('palette turns the eraser on and off', (tester) async {
      final state = await tester._pumpEditor();
      state.setTool(Pen.currentPen);
      await tester._pencil('squeeze');
      final eraser = find.descendant(
        of: find.byType(PencilPalette),
        matching: find.byTooltip(t.editor.toolbar.toggleEraser),
      );
      await tester.tap(eraser);
      await tester.pump();
      expect(state.currentTool, isA<Eraser>());
      await tester.tap(eraser);
      await tester.pump();
      expect(state.currentTool, Pen.currentPen);
    }, variant: iOS);

    test('palette keeps the preset colors and their names', () {
      stows.pinnedColors.value = [Colors.red.toARGB32().toString()];
      addTearDown(() => stows.pinnedColors.value = []);
      final red = PencilPalette.colors.first;
      expect(red, Colors.red);
      expect(ColorBar.findColorName(red), t.editor.colors.red);
    });

    testWidgets('double-tap does nothing while typing', (tester) async {
      final state = await tester._pumpEditor();
      state.currentTool = Tool.textEditing;
      await tester._pencil('tap');
      expect(state.currentTool, Tool.textEditing);
    }, variant: iOS);
  });
}

extension on WidgetTester {
  Future<EditorState> _pumpEditor() async {
    await pumpWidget(MaterialApp(home: Editor(path: '/apple-pencil-test')));
    await pump();
    final editorState = state<EditorState>(find.byType(Editor));
    addTearDown(editorState.cancelAutosaveAndMarkSaved);
    return editorState;
  }

  Future<void> _pencil(
    String gesture, {
    bool isIgnored = false,
    Offset? location,
  }) async {
    await binding.defaultBinaryMessenger.handlePlatformMessage(
      ApplePencil.channel.name,
      ApplePencil.channel.codec.encodeMethodCall(
        MethodCall(gesture, {
          'isIgnored': isIgnored,
          if (location != null) ...{'x': location.dx, 'y': location.dy},
        }),
      ),
      null,
    );
    await pump();
    // the palette's opening animation
    await pump(const Duration(milliseconds: 200));
  }
}
