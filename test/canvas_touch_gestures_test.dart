import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/canvas_gesture_detector.dart';
import 'package:saber/components/canvas/interactive_canvas.dart';
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/data/tools/pen.dart';
import 'package:saber/pages/editor/editor.dart';

import 'utils/test_mock_channel_handlers.dart';

void main() {
  group('Canvas touch gestures', () {
    setUp(() {
      FlavorConfig.setup();
      FileManager.documentsDirectory =
          '$tmpDir/canvas_touch_gestures_test/'
          '${FileManager.appRootDirectoryPrefix}';
      stows.editorFingerDrawing.value = false;
      stows.lastSingleFingerPanLock.value = false;
    });

    const iOS = TargetPlatformVariant({TargetPlatform.iOS});

    for (final locked in [false, true]) {
      testWidgets('one finger pans if not locked (locked: $locked)', (
        tester,
      ) async {
        stows.lastSingleFingerPanLock.value = locked;
        final state = await tester._pumpEditor();
        final before = tester._canvasY;
        await tester.drag(
          find.byType(CanvasGestureDetector),
          const Offset(0, -100),
        );
        await tester.pump();
        expect(tester._canvasY, locked ? before : lessThan(before));
        expect(state.coreInfo.pages.first.strokes, isEmpty);
        await tester.pump(const Duration(seconds: 6)); // hides the HUD
      }, variant: iOS);
    }

    testWidgets('two fingers undo and three fingers redo', (tester) async {
      final state = await tester._pumpEditor();
      final strokes = state.coreInfo.pages.first.strokes;
      await tester._drawWithStylus();
      expect(strokes, hasLength(1));

      await tester._tapWithFingers(2);
      expect(strokes, isEmpty);
      await tester._tapWithFingers(3);
      expect(strokes, hasLength(1));
    }, variant: iOS);

    testWidgets('a palm right after writing does not undo', (tester) async {
      final state = await tester._pumpEditor();
      await tester._drawWithStylus();
      await tester._tapWithFingers(2, at: const Duration(milliseconds: 200));
      expect(state.coreInfo.pages.first.strokes, hasLength(1));
    }, variant: iOS);

    testWidgets('pinching does not undo', (tester) async {
      final state = await tester._pumpEditor();
      await tester._drawWithStylus();
      await tester._tapWithFingers(2, move: const Offset(60, 0));
      expect(state.coreInfo.pages.first.strokes, hasLength(1));
      await tester.pump(const Duration(seconds: 6)); // hides the HUD
    }, variant: iOS);

    testWidgets('two fingers do not undo on Android', (tester) async {
      final state = await tester._pumpEditor();
      await tester._drawWithStylus();
      await tester._tapWithFingers(2);
      expect(state.coreInfo.pages.first.strokes, hasLength(1));
    }, variant: const TargetPlatformVariant({TargetPlatform.android}));
  });
}

extension on WidgetTester {
  Future<EditorState> _pumpEditor() async {
    await pumpWidget(MaterialApp(home: Editor(path: '/canvas-touch-test')));
    await pump();
    final editorState = state<EditorState>(find.byType(Editor));
    addTearDown(editorState.cancelAutosaveAndMarkSaved);
    editorState.setTool(Pen.currentPen);
    return editorState;
  }

  double get _canvasY =>
      widget<InteractiveCanvasViewer>(find.byType(InteractiveCanvasViewer))
          .transformationController!
          .value
          .getTranslation()
          .y;

  Future<void> _drawWithStylus() async {
    final gesture = await createGesture(kind: PointerDeviceKind.stylus);
    await gesture.down(getCenter(find.byType(Editor)));
    for (var i = 0; i < 10; ++i) {
      await gesture.moveBy(const Offset(5, 5));
    }
    await gesture.up();
    await pump(const Duration(milliseconds: 20));
  }

  /// [at] is relative to [_drawWithStylus].
  Future<void> _tapWithFingers(
    int count, {
    Duration at = const Duration(seconds: 2),
    Offset move = Offset.zero,
  }) async {
    final center = getCenter(find.byType(Editor));
    final fingers = [
      for (var i = 0; i < count; ++i) await createGesture(pointer: 10 + i),
    ];
    for (final (i, finger) in fingers.indexed) {
      await finger.down(center + Offset(50.0 * i, 0), timeStamp: at);
    }
    if (move != Offset.zero) {
      await fingers.last.moveBy(move, timeStamp: at);
    }
    for (final finger in fingers) {
      await finger.up(timeStamp: at + const Duration(milliseconds: 100));
    }
    await pump(const Duration(milliseconds: 20));
  }
}
