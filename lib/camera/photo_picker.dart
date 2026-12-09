import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

/// Picking pictures the user already has.
///
/// Behind this is Android's own Photo Picker, which hands over only the
/// pictures the user taps. That is why Harvestly asks for no storage
/// permission at all: it never gets to look through the gallery itself.
///
/// It sits behind a small interface so a test can hand the screens a fake
/// and never open a real picker.
abstract class PhotoPicker {
  /// One picture, or null when the user backed out.
  Future<File?> pickOne();

  /// Up to [limit] pictures. Empty when the user backed out.
  Future<List<File>> pickMany(int limit);
}

/// The real picker.
class GalleryPhotoPicker implements PhotoPicker {
  GalleryPhotoPicker({ImagePicker? picker}) : _picker = picker ?? ImagePicker();

  /// Pictures are shrunk on the way in: a diary photo never needs to be
  /// bigger than this, and the app's folder stays small.
  static const double maxWidth = 1600;
  static const int quality = 85;

  final ImagePicker _picker;

  @override
  Future<File?> pickOne() async {
    try {
      final XFile? picked = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: maxWidth,
        imageQuality: quality,
      );
      return picked == null ? null : File(picked.path);
    } catch (error) {
      debugPrint('Harvestly photos: the picker failed ($error)');
      return null;
    }
  }

  @override
  Future<List<File>> pickMany(int limit) async {
    if (limit <= 0) return <File>[];
    try {
      // The picker refuses a limit of 1, so one free slot asks for one
      // picture the single-pick way instead.
      if (limit == 1) {
        final File? one = await pickOne();
        return one == null ? <File>[] : <File>[one];
      }
      final List<XFile> picked = await _picker.pickMultiImage(
        maxWidth: maxWidth,
        imageQuality: quality,
        limit: limit,
      );
      return <File>[for (final XFile one in picked) File(one.path)];
    } catch (error) {
      debugPrint('Harvestly photos: the picker failed ($error)');
      return <File>[];
    }
  }
}
