import 'dart:io';

import 'package:camera/camera.dart';
import 'package:material_ui/material_ui.dart';

/// How starting the camera went.
enum CameraStart {
  /// The preview is running.
  ready,

  /// Android refused, or the user said no to its pop-up.
  denied,

  /// Something else went wrong: no camera, or it is already in use.
  failed,
}

/// The camera, behind a small door.
///
/// The screens only ever talk to this, so a test can hand them a fake and
/// walk the whole flow with no real camera. The preview comes back as a
/// widget because only the real camera knows how to draw itself.
abstract class CameraService {
  /// Opens the back camera. On Android this is also what makes the
  /// permission pop-up appear the first time.
  Future<CameraStart> start();

  /// Lets the camera go. Called when the screen closes and when the app
  /// goes to the background.
  Future<void> stop();

  /// Whether the preview is running now.
  bool get isReady;

  /// Whether the flash is set to fire.
  bool get flashOn;

  /// Turns the flash on or off.
  Future<void> setFlash(bool on);

  /// Takes a picture and returns the file it landed in, or null when it
  /// could not.
  Future<File?> takePicture();

  /// The live preview, or an empty box when the camera is not running.
  Widget preview();
}

/// The real camera, wrapped so nothing else imports the camera package.
class DeviceCameraService implements CameraService {
  DeviceCameraService();

  /// How big a picture is taken. Medium is plenty for a leaf and keeps the
  /// files small enough to sit in the app's own folder.
  static const ResolutionPreset resolution = ResolutionPreset.medium;

  CameraController? _controller;
  bool _flashOn = false;

  @override
  bool get isReady => _controller?.value.isInitialized ?? false;

  @override
  bool get flashOn => _flashOn;

  @override
  Future<CameraStart> start() async {
    if (isReady) return CameraStart.ready;
    try {
      final List<CameraDescription> cameras = await availableCameras();
      if (cameras.isEmpty) return CameraStart.failed;

      // Harvestly only ever uses the back camera.
      final CameraDescription back = cameras.firstWhere(
        (CameraDescription one) =>
            one.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );

      final CameraController controller = CameraController(
        back,
        resolution,
        enableAudio: false,
      );
      await controller.initialize();
      await controller.setFlashMode(
        _flashOn ? FlashMode.always : FlashMode.off,
      );
      _controller = controller;
      return CameraStart.ready;
    } on CameraException catch (error) {
      await stop();
      // Android says this when the user refuses, or has refused before.
      if (error.code == 'CameraAccessDenied' ||
          error.code == 'CameraAccessDeniedWithoutPrompt' ||
          error.code == 'CameraAccessRestricted') {
        return CameraStart.denied;
      }
      debugPrint('Harvestly camera: could not start (${error.code})');
      return CameraStart.failed;
    } catch (error) {
      await stop();
      debugPrint('Harvestly camera: could not start ($error)');
      return CameraStart.failed;
    }
  }

  @override
  Future<void> stop() async {
    final CameraController? controller = _controller;
    _controller = null;
    try {
      await controller?.dispose();
    } catch (error) {
      debugPrint('Harvestly camera: could not let go ($error)');
    }
  }

  @override
  Future<void> setFlash(bool on) async {
    _flashOn = on;
    try {
      await _controller?.setFlashMode(on ? FlashMode.always : FlashMode.off);
    } catch (error) {
      debugPrint('Harvestly camera: could not set the flash ($error)');
    }
  }

  @override
  Future<File?> takePicture() async {
    final CameraController? controller = _controller;
    if (controller == null || !controller.value.isInitialized) return null;
    try {
      final XFile shot = await controller.takePicture();
      return File(shot.path);
    } catch (error) {
      debugPrint('Harvestly camera: could not take the picture ($error)');
      return null;
    }
  }

  @override
  Widget preview() {
    final CameraController? controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return const SizedBox.expand();
    }
    return CameraPreview(controller);
  }
}
