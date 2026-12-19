import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/image/editor_image.dart';
import 'package:saber/components/toolbar/photo_source_sheet.dart';
import 'package:saber/components/toolbar/toolbar.dart';
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/data/tools/select.dart';
import 'package:saber/i18n/strings.g.dart';
import 'package:saber/pages/editor/editor.dart';

import 'utils/test_mock_channel_handlers.dart';

final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk'
  '+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

void main() {
  group('Take photo', () {
    late _FakeImagePicker picker;

    setUp(() {
      FlavorConfig.setup();
      FileManager.documentsDirectory =
          '$tmpDir/camera_photo_test/'
          '${FileManager.appRootDirectoryPrefix}';
      ImagePickerPlatform.instance = picker = _FakeImagePicker();
    });

    final iOS = TargetPlatformVariant.only(TargetPlatform.iOS);

    testWidgets('inserts the photo and selects it', (tester) async {
      final state = await tester._openSheet();
      picker.takePhoto = () async =>
          XFile.fromData(_png, path: 'photo.jpg', name: 'photo.jpg');

      await tester.tap(find.text(t.editor.photoSource.takePhoto));
      await tester.runAsync(() => Future.delayed(const .new(seconds: 1)));
      await tester.pump();

      final images = state.coreInfo.pages.first.images;
      expect(images, hasLength(1));
      expect(images.single, isA<PngEditorImage>());
      expect(images.single.extension, '.jpg');
      expect(state.currentTool, Select.currentSelect);
      expect(state.history.canUndo, isTrue);
    }, variant: iOS);

    testWidgets('does nothing if the camera is cancelled', (tester) async {
      final state = await tester._openSheet();
      picker.takePhoto = () async => null;
      await tester.tap(find.text(t.editor.photoSource.takePhoto));
      await tester.pumpAndSettle();
      expect(picker.calls, 1);
      expect(state.coreInfo.pages.first.images, isEmpty);
      expect(find.byType(SnackBar), findsNothing);
    }, variant: iOS);

    testWidgets('explains how to allow the camera', (tester) async {
      final state = await tester._openSheet();
      picker.takePhoto = () =>
          throw PlatformException(code: 'camera_access_denied');
      await tester.tap(find.text(t.editor.photoSource.takePhoto));
      await tester.pumpAndSettle();
      expect(find.text(t.editor.photoSource.cameraUnavailable), findsOneWidget);
      expect(state.coreInfo.pages.first.images, isEmpty);
    }, variant: iOS);

    testWidgets('dismissing the sheet does nothing', (tester) async {
      final state = await tester._openSheet();
      await tester.tap(find.text(t.common.cancel));
      await tester.pumpAndSettle();
      expect(find.byType(PhotoSourceSheet), findsNothing);
      expect(picker.calls, 0);
      expect(state.coreInfo.pages.first.images, isEmpty);
    }, variant: iOS);

    testWidgets('is only offered on iOS', (tester) async {
      expect(PhotoSourceSheet.isCameraSupported, isFalse);
    }, variant: TargetPlatformVariant.all(excluding: {TargetPlatform.iOS}));
  });
}

class _FakeImagePicker extends ImagePickerPlatform {
  Future<XFile?> Function() takePhoto = () async => null;
  var calls = 0;

  @override
  Future<XFile?> getImageFromSource({
    required ImageSource source,
    ImagePickerOptions options = const ImagePickerOptions(),
  }) {
    expect(source, ImageSource.camera);
    ++calls;
    return takePhoto();
  }
}

extension on WidgetTester {
  /// Opens the editor and taps the toolbar's photo button.
  Future<EditorState> _openSheet() async {
    await pumpWidget(MaterialApp(home: Editor(path: '/camera-photo-test')));
    await pump();
    final editorState = state<EditorState>(find.byType(Editor));
    addTearDown(editorState.cancelAutosaveAndMarkSaved);
    await tap(
      find.descendant(
        of: find.byType(Toolbar),
        matching: find.byTooltip(t.editor.toolbar.photo),
      ),
    );
    await pumpAndSettle();
    expect(find.byType(PhotoSourceSheet), findsOneWidget);
    return editorState;
  }
}
