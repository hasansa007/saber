import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:saber/i18n/strings.g.dart';

enum PhotoSource { camera, files }

/// Asks where to insert a photo from. Returns null if it's dismissed.
class PhotoSourceSheet extends StatelessWidget {
  const new({super.key});

  /// The camera is only available on iOS, through `image_picker_ios`.
  static bool get isCameraSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  static Future<PhotoSource?> show(BuildContext context) =>
      showCupertinoModalPopup<PhotoSource>(
        context: context,
        builder: (context) => const PhotoSourceSheet(),
      );

  /// Returns null if the user cancels.
  /// Throws a [PlatformException] if the camera can't be used.
  static Future<XFile?> takePhoto() =>
      ImagePickerPlatform.instance.getImageFromSource(
        source: ImageSource.camera,
        options: const ImagePickerOptions(requestFullMetadata: false),
      );

  @override
  Widget build(BuildContext context) {
    return CupertinoActionSheet(
      actions: [
        for (final (source, label) in [
          (PhotoSource.camera, t.editor.photoSource.takePhoto),
          (PhotoSource.files, t.editor.photoSource.chooseImages),
        ])
          CupertinoActionSheetAction(
            onPressed: () => Navigator.of(context).pop(source),
            child: Text(label),
          ),
      ],
      cancelButton: CupertinoActionSheetAction(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(t.common.cancel),
      ),
    );
  }
}
