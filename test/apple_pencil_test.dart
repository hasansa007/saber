import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/toolbar/color_option.dart';
import 'package:saber/components/toolbar/pencil_palette.dart';
import 'package:saber/components/toolbar/size_picker.dart';
import 'package:saber/data/apple_pencil.dart';
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/data/tools/_tool.dart';
import 'package:saber/data/tools/eraser.dart';
import 'package:saber/data/tools/highlighter.dart';
import 'package:saber/data/tools/pen.dart';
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

      expect(inPalette(find.byType(SizePicker)), findsNothing);
      await tester.tap(inPalette(find.byTooltip(Pen.currentPen.name)));
      await tester.pump();
      expect(state.currentTool, Pen.currentPen);
      expect(inPalette(find.byType(SizePicker)), findsOneWidget);

      final color = PencilPalette.colors[2];
      await tester.tap(inPalette(find.byType(ColorOption)).at(2));
      await tester.pump();
      expect(Pen.currentPen.color.toARGB32(), color.toARGB32());
      expect(find.byType(PencilPalette), findsOneWidget);
    }, variant: iOS);

    testWidgets('touching outside closes the palette', (tester) async {
      await tester._pumpEditor();
      await tester._pencil('squeeze', location: const Offset(400, 100));
      await tester.tapAt(const Offset(20, 400));
      await tester.pump();
      expect(find.byType(PencilPalette), findsNothing);
    }, variant: iOS);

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
  }
}
