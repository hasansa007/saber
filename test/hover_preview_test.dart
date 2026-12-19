import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/hover_preview.dart';
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/data/tools/_tool.dart';
import 'package:saber/data/tools/eraser.dart';
import 'package:saber/data/tools/pen.dart';
import 'package:saber/pages/editor/editor.dart';

import 'utils/test_mock_channel_handlers.dart';

void main() {
  group('Hover preview', () {
    const iOS = TargetPlatformVariant({TargetPlatform.iOS});

    setUp(() {
      FlavorConfig.setup();
      FileManager.documentsDirectory =
          '$tmpDir/hover_preview_test/${FileManager.appRootDirectoryPrefix}';
    });

    for (final kind in [PointerDeviceKind.stylus, PointerDeviceKind.mouse]) {
      testWidgets('in the editor with a ${kind.name}', (tester) async {
        await tester.pumpWidget(
          MaterialApp(home: Editor(path: '/hover-preview-test')),
        );
        await tester.pump();
        final editor = tester.state<EditorState>(find.byType(Editor));
        addTearDown(editor.cancelAutosaveAndMarkSaved);
        final preview = tester.state<HoverPreviewState>(
          find.byType(HoverPreview),
        );
        final page = editor.coreInfo.pages.first.renderBox!;
        final position = page.localToGlobal(const Offset(300, 200));

        final pencil = await tester.createGesture(kind: kind);
        await pencil.addPointer(location: position);
        await pencil.moveTo(position + const Offset(5, 5));
        expect(preview.isVisible, kind == PointerDeviceKind.stylus);

        await pencil.down(position);
        expect(preview.isVisible, false, reason: 'Hidden while drawing');
        await pencil.up();

        await pencil.moveTo(position);
        await pencil.removePointer();
        await tester.pump();
        expect(preview.isVisible, false, reason: 'Pencil was lifted');
      }, variant: iOS);
    }

    testWidgets('shows the size and color of the tool', (tester) async {
      final pencil = await tester.createGesture(kind: .stylus);
      Future<void> pump(Tool tool) => tester.pumpWidget(
        MaterialApp(
          home: HoverPreview(
            tool: tool,
            invert: false,
            getPageScale: (_) => 2,
            child: const SizedBox.expand(),
          ),
        ),
      );
      final paint = find.descendant(
        of: find.byType(HoverPreview),
        matching: find.byType(CustomPaint),
      );

      final pen = Pen.fountainPen()..color = const Color(0xFF123456);
      pen.options.size = 8;
      await pump(pen);
      await pencil.addPointer(location: const Offset(90, 90));
      await pencil.moveTo(const Offset(100, 100));
      await tester.pump();
      expect(
        paint,
        paints..circle(x: 100, y: 100, radius: 8, color: pen.color),
      );

      await pump(Eraser(size: 10));
      expect(paint, paints..circle(x: 100, y: 100, radius: 20));

      await pump(Tool.textEditing);
      expect(paint, isNot(paints..circle()));
    }, variant: iOS);

    testWidgets('does nothing on Android', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: HoverPreview(
            tool: Eraser(),
            invert: false,
            getPageScale: (_) => 1,
            child: const Text('child'),
          ),
        ),
      );
      expect(
        find.descendant(
          of: find.byType(HoverPreview),
          matching: find.byType(MouseRegion),
        ),
        findsNothing,
      );
    }, variant: const TargetPlatformVariant({TargetPlatform.android}));
  });
}
