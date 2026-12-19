import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/ruler/ruler_controller.dart';
import 'package:saber/components/canvas/ruler/ruler_overlay.dart';
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/data/tools/pen.dart';
import 'package:saber/i18n/strings.g.dart';
import 'package:saber/pages/editor/editor.dart';

import 'utils/test_mock_channel_handlers.dart';

void main() {
  group('Ruler', () {
    const iOS = TargetPlatformVariant({TargetPlatform.iOS});

    setUp(() {
      FlavorConfig.setup();
      FileManager.documentsDirectory =
          '$tmpDir/ruler_test/${FileManager.appRootDirectoryPrefix}';
      stows.editorFingerDrawing.value = false;
    });

    testWidgets('is shown from the app bar', (tester) async {
      final editor = await tester._pumpEditor();
      expect(find.byType(RulerOverlay), findsNothing);

      for (final (name, type) in [
        (t.editor.toolbar.ruler, RulerType.ruler),
        (t.editor.toolbar.protractor, RulerType.protractor),
        (t.editor.toolbar.protractor, null),
      ]) {
        await tester.tap(find.byTooltip(t.editor.toolbar.ruler));
        await tester.pumpAndSettle();
        await tester.tap(find.text(name));
        await tester.pumpAndSettle();
        expect(editor.ruler.type, type);
        expect(
          find.byType(RulerOverlay),
          type == null ? findsNothing : findsOneWidget,
        );
      }
    }, variant: iOS);

    testWidgets('has no button on Android', (tester) async {
      await tester._pumpEditor();
      expect(find.byTooltip(t.editor.toolbar.ruler), findsNothing);
    }, variant: const TargetPlatformVariant({TargetPlatform.android}));

    testWidgets('a finger moves it without moving the canvas', (tester) async {
      final editor = await tester._pumpEditor(RulerType.ruler);
      final page = editor.coreInfo.pages.first.renderBox!;
      final pageBefore = page.localToGlobal(.zero);
      final before = editor.ruler.center!;

      await tester.dragFrom(tester._rulerCenter(editor), const Offset(40, -60));
      await tester.pump();
      expect(
        (editor.ruler.center! - before - const Offset(40, -60)).distance,
        lessThan(1),
      );
      expect(page.localToGlobal(.zero), pageBefore);
      expect(editor.coreInfo.pages.first.strokes, isEmpty);

      // Outside of the ruler
      final moved = editor.ruler.center!;
      await tester.dragFrom(
        tester._rulerCenter(editor) + const Offset(0, 150),
        const Offset(0, -80),
      );
      await tester.pump();
      expect(editor.ruler.center, moved);
      expect(page.localToGlobal(.zero), isNot(pageBefore));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 6)); // hides the HUD
    }, variant: iOS);

    testWidgets('two fingers rotate it', (tester) async {
      final editor = await tester._pumpEditor(RulerType.ruler);
      await tester._rotate(editor, 31.2);
      // Counterclockwise is positive
      expect(editor.ruler.degrees, 180 - 31);
      await tester._rotate(editor, -62.3);
      expect(editor.ruler.degrees, 31);
      await tester._rotate(editor, -13);
      expect(editor.ruler.degrees, 45, reason: 'Sticks to 45 degrees');
    }, variant: iOS);

    testWidgets('a two-finger tap on it does not undo', (tester) async {
      final editor = await tester._pumpEditor();
      editor.setTool(Pen.fountainPen());
      await tester._draw(const Offset(200, 450), const Offset(400, 470));
      expect(editor.coreInfo.pages.first.strokes.length, 1);

      editor.ruler.type = RulerType.ruler;
      editor.setTool(Pen.fountainPen());
      await tester.pump(const Duration(seconds: 1));
      final center = tester._rulerCenter(editor);
      final first = await tester.startGesture(center);
      final second = await tester.startGesture(center + const Offset(60, 0));
      await first.up();
      await second.up();
      await tester.pump();
      expect(editor.coreInfo.pages.first.strokes.length, 1);
    }, variant: iOS);

    for (final degrees in [0, 3, 30, 75]) {
      testWidgets('strokes follow its edge at $degrees°', (tester) async {
        final editor = await tester._pumpEditor(RulerType.ruler);
        editor.setTool(Pen.fountainPen());
        await tester._rotate(editor, -degrees.toDouble());
        expect(editor.ruler.degrees, degrees);

        final along = Offset.fromDirection(-degrees * pi / 180);
        final outwards = Offset(along.dy, -along.dx);
        final center = tester._rulerCenter(editor);
        final edge = center + outwards * RulerController.rulerSize.height / 2;
        await tester._draw(
          edge - along * 100 + outwards * 10,
          edge + along * 100 - outwards * 15,
        );

        final page = editor.coreInfo.pages.first;
        final points = [
          for (final point in page.strokes.single.points)
            page.renderBox!.localToGlobal(point),
        ];
        for (final point in points) {
          final distance =
              (point - edge).dx * outwards.dx + (point - edge).dy * outwards.dy;
          expect(distance, inInclusiveRange(0.5, 5));
          final first = points.first;
          expect(
            (point - first).dx * outwards.dx + (point - first).dy * outwards.dy,
            closeTo(0, 0.01),
          );
        }
        expect((points.last - points.first).distance, closeTo(200, 1));
      }, variant: iOS);
    }

    testWidgets('strokes far from it are free', (tester) async {
      final editor = await tester._pumpEditor(RulerType.ruler);
      editor.setTool(Pen.fountainPen());
      final start = tester._rulerCenter(editor) + const Offset(-100, 100);
      await tester._draw(start, start + const Offset(150, 60));
      final page = editor.coreInfo.pages.first;
      final points = page.strokes.single.points;
      expect(
        (page.renderBox!.localToGlobal(points.last) -
                start -
                const Offset(150, 60))
            .distance,
        lessThan(1),
      );
    }, variant: iOS);

    testWidgets('strokes follow the arc of the protractor', (tester) async {
      tester.view.physicalSize = const Size(1100, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final editor = await tester._pumpEditor(RulerType.protractor);
      editor.setTool(Pen.fountainPen());
      final center = tester._rulerCenter(editor);
      const radius = RulerController.protractorRadius;
      await tester._draw(
        center + Offset.fromDirection(-pi / 3, radius + 5),
        center + Offset.fromDirection(-2 * pi / 3, radius - 15),
      );
      final page = editor.coreInfo.pages.first;
      for (final point in page.strokes.single.points) {
        final distance = (page.renderBox!.localToGlobal(point) - center);
        expect(distance.distance, inInclusiveRange(radius + 0.5, radius + 5));
      }
    }, variant: iOS);
  });
}

extension on WidgetTester {
  Future<EditorState> _pumpEditor([RulerType? type]) async {
    await pumpWidget(MaterialApp(home: Editor(path: '/ruler-test')));
    await pump();
    final editor = state<EditorState>(find.byType(Editor));
    addTearDown(editor.cancelAutosaveAndMarkSaved);
    if (type != null) {
      editor.ruler.type = type;
      editor.setTool(editor.currentTool);
      await pump();
    }
    return editor;
  }

  Offset _rulerCenter(EditorState editor) =>
      renderObject<RenderBox>(find.byType(RulerOverlay))
          .localToGlobal(editor.ruler.center!);

  /// Rotates the ruler clockwise with two fingers on it.
  Future<void> _rotate(EditorState editor, double degrees) async {
    final center = _rulerCenter(editor);
    final start = editor.ruler.rotation;
    Offset offset(double t) =>
        Offset.fromDirection(start + degrees * pi / 180 * t, 100);
    final first = await startGesture(center - offset(0));
    final second = await startGesture(center + offset(0));
    for (double t = 0.05; t < 1.01; t += 0.05) {
      await first.moveTo(center - offset(min(t, 1)));
      await second.moveTo(center + offset(min(t, 1)));
    }
    await first.up();
    await second.up();
    await pump();
  }

  Future<void> _draw(Offset from, Offset to) async {
    final pencil = await startGesture(from, kind: .stylus);
    for (double t = 0.05; t < 1.01; t += 0.05) {
      await pencil.moveTo(Offset.lerp(from, to, min(t, 1))!);
    }
    await pencil.up();
    await pump();
  }
}
