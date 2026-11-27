import 'package:flutter/material.dart';
import 'package:image_cropper/image_cropper.dart';

import '../ui/theme.dart';

/// Opens the crop screen for the picked image at [path].
///
/// Returns the cropped file path, or `null` when the user cancels (so the caller drops the
/// image). If the native cropper cannot start, the original [path] is returned so the
/// upload still works. [square] locks a 1:1 crop (selfie, profile photo); documents can be
/// cropped freely.
Future<String?> cropPickedImage(
  String path, {
  bool square = false,
  String title = 'Crop image',
}) async {
  try {
    final cropped = await ImageCropper().cropImage(
      sourcePath: path,
      compressQuality: 90,
      maxWidth: square ? 800 : 1600,
      maxHeight: square ? 800 : 1600,
      aspectRatio: square ? const CropAspectRatio(ratioX: 1, ratioY: 1) : null,
      uiSettings: [
        AndroidUiSettings(
          toolbarTitle: title,
          toolbarColor: Brand.violet,
          toolbarWidgetColor: Colors.white,
          activeControlsWidgetColor: Brand.violet,
          lockAspectRatio: square,
          initAspectRatio: square
              ? CropAspectRatioPreset.square
              : CropAspectRatioPreset.original,
        ),
        IOSUiSettings(
          title: title,
          doneButtonTitle: 'Done',
          cancelButtonTitle: 'Cancel',
          aspectRatioLockEnabled: square,
          resetAspectRatioEnabled: !square,
          aspectRatioPickerButtonHidden: square,
        ),
      ],
    );
    return cropped?.path;
  } catch (_) {
    return path;
  }
}
