import 'dart:convert';
import 'dart:math';

import 'package:collection/collection.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perfect_freehand/perfect_freehand.dart';
import 'package:saber/components/canvas/_stroke.dart';
import 'package:saber/data/apple_pencil.dart';
import 'package:saber/data/editor/page.dart';
import 'package:saber/data/editor/shape_recognizer.dart';
import 'package:saber/data/editor/shape_snapper.dart';
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/data/tools/pen.dart';
import 'package:saber/pages/editor/editor.dart';
import 'package:sbn/has_size.dart';

import 'utils/test_mock_channel_handlers.dart';

/// Points along [corners], with some noise like a real hand.
List<Offset> _handDrawn(List<Offset> corners, {double noise = 3}) {
  final random = Random(1);
  return [
    for (int i = 0; i < corners.length - 1; ++i)
      for (double t = 0; t < 1; t += 0.05)
        Offset.lerp(corners[i], corners[i + 1], t)! +
            Offset(random.nextDouble() - 0.5, random.nextDouble() - 0.5) *
                noise,
    corners.last,
  ];
}

List<Offset> _curve(Offset Function(double t) at) =>
    _handDrawn([for (int i = 0; i <= 48; ++i) at(i / 48)], noise: 2);

final _circle = _handDrawn([
  for (int i = 0; i <= 12; ++i)
    const Offset(200, 200) + Offset.fromDirection(i / 12 * 2 * pi, 80),
]);
final _rectangle = _handDrawn(const [
  Offset(100, 100),
  Offset(300, 105),
  Offset(296, 220),
  Offset(103, 216),
  Offset(98, 102),
]);
final _zigzag = _handDrawn(const [
  Offset(100, 100),
  Offset(130, 200),
  Offset(160, 110),
  Offset(190, 205),
  Offset(220, 100),
  Offset(250, 200),
]);

Stroke _stroke(List<Offset> points, {StrokeOptions? options}) => Stroke(
  color: Colors.black,
  pressureEnabled: true,
  options: options ?? StrokeOptions(size: 5),
  pageIndex: 0,
  page: const HasSize(EditorPage.defaultSize),
  toolId: .fountainPen,
)..addPoints(points);

Rect _bounds(Stroke stroke) => Path.from(stroke.highQualityPath).getBounds();

void _expectCorners(List<Offset> points, List<Offset> corners) {
  for (final corner in corners) {
    expect(points.map((point) => (point - corner).distance).min, lessThan(8));
  }
}

void main() {
  group('Snap to shape', () {
    test('circle', () {
      final (shape, :isLine) = _stroke(_circle).snapToShape()!;
      expect(isLine, false);
      for (final point in shape.points) {
        expect((point - const Offset(200, 200)).distance, closeTo(80, 3));
      }
      expect(shape.points.first, shape.points.last);
    });

    test('ellipse', () {
      final bounds = _bounds(
        _stroke(
          _curve((t) => Offset(100 * cos(t * 2 * pi), 50 * sin(t * 2 * pi))),
        ).snapToShape()!.$1,
      );
      expect(bounds.width, closeTo(200, 10));
      expect(bounds.height, closeTo(100, 10));
    });

    test('upright rectangle', () {
      final (:points, :isLine) = ShapeRecognizer.recognize(_rectangle)!;
      expect(isLine, false);
      expect(points.length, 5);
      for (int i = 1; i < 5; ++i) {
        final side = points[i] - points[i - 1];
        expect(min(side.dx.abs(), side.dy.abs()), closeTo(0, 0.01));
      }
      _expectCorners(points, const [Offset(100, 102), Offset(298, 218)]);
    });

    const polygons = {
      'triangle': [Offset(200, 100), Offset(300, 270), Offset(100, 272)],
      'triangle from the bottom': [
        Offset(100, 272),
        Offset(200, 100),
        Offset(300, 270),
      ],
      'right triangle': [Offset(100, 100), Offset(100, 270), Offset(300, 270)],
      'flat triangle': [Offset(100, 200), Offset(400, 200), Offset(150, 120)],
      'tall rectangle': [
        Offset(100, 100),
        Offset(100, 400),
        Offset(180, 400),
        Offset(180, 100),
      ],
      'rotated rectangle': [
        Offset(100, 200),
        Offset(250, 100),
        Offset(320, 205),
        Offset(170, 305),
      ],
      'parallelogram': [
        Offset(100, 200),
        Offset(300, 200),
        Offset(380, 100),
        Offset(180, 100),
      ],
    };
    polygons.forEach((name, corners) {
      test('$name in both directions', () {
        for (final corners in [corners, corners.reversed.toList()]) {
          // Start in the middle of a side, like people often do
          for (final start in [
            corners.first,
            Offset.lerp(corners.last, corners.first, 0.5)!,
          ]) {
            final (:points, :isLine) = ShapeRecognizer.recognize(
              _handDrawn([
                start,
                if (start != corners.first) corners.first,
                ...corners.skip(1),
                start,
              ]),
            )!;
            expect(isLine, false);
            expect(points.length, corners.length + 1);
            _expectCorners(points, corners);
          }
        }
      });
    });

    test('line is snapped to the axis', () {
      final (shape, :isLine) = _stroke(
        _handDrawn(const [Offset(100, 100), Offset(400, 108)]),
      ).snapToShape()!;
      expect(isLine, true);
      expect(shape.points.first.dy, shape.points.last.dy);
    });

    test('quick line with few points', () {
      final (shape, :isLine) = _stroke(const [
        Offset(100, 100),
        Offset(201, 199),
        Offset(300, 300),
      ]).snapToShape()!;
      expect(isLine, true);
      expect(shape.points.last, const Offset(300, 300));
    });

    final notShapes = {
      'zigzag': _zigzag,
      'small circle': [for (final p in _circle) p * 0.2],
      'dot': const [Offset(100, 100), Offset(100, 100)],
      'curve': _curve((t) => Offset(300 * t, 30 * sin(t * pi))),
      'L': _handDrawn(const [.zero, Offset(0, 150), Offset(120, 150)]),
      'V': _handDrawn(const [.zero, Offset(50, 150), Offset(100, 0)]),
      'S': _curve((t) => Offset(40 * sin(t * 2 * pi), t * 160)),
      'figure eight': _curve(
        (t) => Offset(40 * sin(t * 4 * pi), 80 * cos(t * 2 * pi)),
      ),
      'spiral': _curve((t) => Offset.fromDirection(t * 4 * pi, 30 + 60 * t)),
      'wave': _curve((t) => Offset(300 * t, 25 * sin(t * 10 * pi))),
    };
    notShapes.forEach((name, points) {
      test("doesn't change a $name", () {
        expect(_stroke(points).snapToShape(), null);
      });
    });

    test('sides have the same thickness everywhere', () {
      for (final size in [5.0, 20.0]) {
        final corners = ShapeRecognizer.recognize(_rectangle)!.points;
        final (shape, isLine: _) = _stroke(
          _rectangle,
          options: StrokeOptions(size: size),
        ).snapToShape()!;
        for (final path in [shape.highQualityPath, shape.lowQualityPath]) {
          for (int i = 1; i < corners.length; ++i) {
            final side = corners[i] - corners[i - 1];
            final normal = Offset.fromDirection(
              side.direction + pi / 2,
              size * 0.4,
            );
            for (double t = 0.05; t < 1; t += 0.05) {
              final point = corners[i - 1] + side * t;
              expect(path.contains(point + normal), true);
              expect(path.contains(point - normal), true);
            }
          }
        }
      }
    });

    test("doesn't change the pen, and is the same once saved", () {
      final options = Pen.pencilOptions;
      final (shape, isLine: _) = _stroke(
        _rectangle,
        options: options,
      ).snapToShape()!;
      expect(options, Pen.pencilOptions);

      final loaded = Stroke.fromJson(
        shape.toJson(),
        fileVersion: 19,
        pageIndex: 0,
        page: const HasSize(EditorPage.defaultSize),
      );
      expect(loaded.options.start.taperEnabled, false);
      expect(_bounds(loaded).width, closeTo(_bounds(shape).width, 0.1));
      expect(_bounds(loaded).height, closeTo(_bounds(shape).height, 0.1));
      expect(jsonEncode(loaded.options.toJson()), isNot(contains('"ts"')));
    });

    for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
      testWidgets('by holding the pen still', (tester) async {
        FlavorConfig.setup();
        FileManager.documentsDirectory =
            '$tmpDir/shape_snap_test/${FileManager.appRootDirectoryPrefix}';
        final haptics = <Object?>[];
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          ApplePencil.channel,
          (call) async {
            if (call.method == 'haptic') haptics.add(call.arguments['type']);
            return null;
          },
        );
        await tester.pumpWidget(
          MaterialApp(home: Editor(path: '/shape-snap-test')),
        );
        await tester.pump();
        final editor = tester.state<EditorState>(find.byType(Editor));
        addTearDown(editor.cancelAutosaveAndMarkSaved);
        editor.setTool(Pen.fountainPen());
        final page = editor.coreInfo.pages.first;

        Future<TestGesture> draw(
          List<Offset> points, {
          PointerDeviceKind kind = .stylus,
        }) async {
          final pencil = await tester.startGesture(
            page.renderBox!.localToGlobal(points.first),
            kind: kind,
          );
          for (final point in points.skip(1)) {
            await pencil.moveTo(page.renderBox!.localToGlobal(point));
          }
          await tester.pump();
          return pencil;
        }

        // Lifted straight away
        var pencil = await draw(_rectangle);
        await pencil.up();
        await tester.pump(ShapeSnapper.holdDuration * 2);
        expect(page.strokes.last.options.streamline, isNot(0));
        expect(haptics, isEmpty);

        // Held
        pencil = await draw(_rectangle);
        await tester.pump(ShapeSnapper.holdDuration);
        await pencil.moveBy(const Offset(30, 30));
        await pencil.up();
        await tester.pump();
        expect(page.strokes.length, 2);
        if (platform == TargetPlatform.iOS) {
          expect(page.strokes.last.options.streamline, 0);
          expect(haptics, ['pathCompleted']);
        } else {
          expect(page.strokes.last.options.streamline, isNot(0));
          expect(haptics, isEmpty);
        }

        if (platform != TargetPlatform.iOS) return;

        // The end of a line can still be moved
        pencil = await draw(
          _handDrawn(const [Offset(100, 100), Offset(400, 300)]),
        );
        await tester.pump(ShapeSnapper.holdDuration);
        await pencil.moveTo(
          page.renderBox!.localToGlobal(const Offset(500, 200)),
        );
        await pencil.up();
        await tester.pump();
        final line = page.strokes.last.points;
        expect(line.length, 3);
        expect((line.last - const Offset(500, 200)).distance, lessThan(1));

        editor.undo();
        expect(page.strokes.length, 2);

        // Drawing with a finger is unchanged
        haptics.clear();
        stows.editorFingerDrawing.value = true;
        addTearDown(() => stows.editorFingerDrawing.value = false);
        await tester.pump(const Duration(seconds: 1));
        final finger = await draw(_rectangle, kind: .touch);
        await tester.pump(ShapeSnapper.holdDuration);
        await finger.up();
        await tester.pump();
        expect(page.strokes.length, 3);
        expect(page.strokes.last.options.streamline, isNot(0));
        expect(haptics, isEmpty);
      }, variant: TargetPlatformVariant({platform}));
    }
  });
}
