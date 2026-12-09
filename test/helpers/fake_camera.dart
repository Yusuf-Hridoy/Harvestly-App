import 'dart:io';

import 'package:harvestly/camera/camera_service.dart';
import 'package:harvestly/camera/photo_picker.dart';
import 'package:harvestly/notifications/android_settings_channel.dart';
import 'package:material_ui/material_ui.dart';

/// A camera that never touches a real one.
///
/// It records what the screens asked for and answers whatever the test
/// sets up, so the whole permission flow can be walked without a phone.
class FakeCameraService implements CameraService {
  /// What [start] should answer.
  CameraStart answer = CameraStart.ready;

  /// How many times the camera was asked to open.
  int starts = 0;

  /// How many times it was let go.
  int stops = 0;

  /// How many pictures were taken.
  int shots = 0;

  /// The file [takePicture] hands back. Null means it failed.
  File? picture;

  bool _ready = false;
  bool _flashOn = false;

  @override
  bool get isReady => _ready;

  @override
  bool get flashOn => _flashOn;

  @override
  Future<CameraStart> start() async {
    starts++;
    _ready = answer == CameraStart.ready;
    return answer;
  }

  @override
  Future<void> stop() async {
    stops++;
    _ready = false;
  }

  @override
  Future<void> setFlash(bool on) async => _flashOn = on;

  @override
  Future<File?> takePicture() async {
    shots++;
    return picture;
  }

  @override
  Widget preview() => const SizedBox.expand();
}

/// A gallery that hands back whatever the test put in it.
class FakePhotoPicker implements PhotoPicker {
  /// What the next pick returns. Empty means the user backed out.
  List<File> files = <File>[];

  /// How many times the picker was opened.
  int picks = 0;

  @override
  Future<File?> pickOne() async {
    picks++;
    return files.isEmpty ? null : files.first;
  }

  @override
  Future<List<File>> pickMany(int limit) async {
    picks++;
    return files.take(limit).toList();
  }
}

/// An Android side that answers about the camera without a real phone.
class FakeCameraSettings extends AndroidSettingsChannel {
  FakeCameraSettings({this.granted = true, this.version = 33});

  /// What Android would say about the camera permission.
  bool granted;

  final int version;

  /// How many times the app's settings page was asked for.
  int settingsOpened = 0;

  @override
  Future<bool> cameraGranted() async => granted;

  @override
  Future<bool> openAppSettings() async {
    settingsOpened++;
    return true;
  }

  @override
  Future<int> sdkInt() async => version;

  @override
  Future<bool> openNotificationSettings() async => true;
}
