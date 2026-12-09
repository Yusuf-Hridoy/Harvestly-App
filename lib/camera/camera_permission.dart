import 'package:shared_preferences/shared_preferences.dart';

import '../notifications/android_settings_channel.dart';

/// What Android says about the camera right now.
enum CameraPermission {
  /// Harvestly may use the camera.
  granted,

  /// It may not, and Harvestly has never asked.
  notAskedYet,

  /// It may not, and Harvestly has asked before.
  refused,
}

/// Remembers whether Harvestly has asked for the camera, and asks Android
/// what the answer is now.
///
/// Same shape as the notification flow in Phase 4: Harvestly explains why
/// first, and only then lets Android put up its own pop-up, because Android
/// only shows that pop-up once.
class CameraPermissionGate {
  const CameraPermissionGate({
    required this.prefs,
    this.settings = const AndroidSettingsChannel(),
  });

  /// Where "we have put Android's pop-up up once" is remembered.
  static const String askedKey = 'camera_asked';

  /// Where the "asked once" flag is kept.
  final SharedPreferences prefs;

  /// The bridge to Android. Tests swap in a fake.
  final AndroidSettingsChannel settings;

  /// Whether Harvestly has ever let Android ask.
  bool get askedBefore => prefs.getBool(askedKey) ?? false;

  /// What Android says, together with what Harvestly remembers.
  Future<CameraPermission> current() async {
    if (await settings.cameraGranted()) return CameraPermission.granted;
    return askedBefore
        ? CameraPermission.refused
        : CameraPermission.notAskedYet;
  }

  /// Remembers that Android's pop-up is about to be shown.
  ///
  /// It is set before the camera starts, not after, because starting the
  /// camera is what makes the pop-up appear.
  Future<void> markAsked() => prefs.setBool(askedKey, true);

  /// Opens this app's page in Android settings.
  Future<bool> openAppSettings() => settings.openAppSettings();
}
