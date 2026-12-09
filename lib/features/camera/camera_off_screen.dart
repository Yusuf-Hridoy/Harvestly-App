import 'package:material_ui/material_ui.dart';

import '../../app/app_colors.dart';
import '../../app/app_theme.dart';
import '../../shared/testing/test_id_wrapper.dart';
import '../../shared/testing/test_ids.dart';

/// What the camera screen shows when it cannot have the camera.
///
/// It keeps the two ways of getting a photo that do not need a camera, so
/// a refused permission never leaves the user stuck.
class CameraOffScreen extends StatelessWidget {
  const CameraOffScreen({
    super.key,
    required this.onClose,
    required this.onOpenSettings,
    required this.onGallery,
    required this.onSample,
    this.message = refusedMessage,
    this.title = refusedTitle,
  });

  /// Android said no.
  static const String refusedTitle = 'Camera is off for Harvestly';
  static const String refusedMessage =
      'To take leaf photos, allow the camera in Android settings. You can '
      'still use the gallery or a sample photo.';

  /// Something else went wrong: no camera, or another app has it.
  static const String brokenTitle = 'The camera could not start.';

  final VoidCallback onClose;
  final VoidCallback onOpenSettings;
  final VoidCallback onGallery;
  final VoidCallback onSample;

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final AppColorSet colors = context.colors;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return TestId(
      TestIds.cameraOffScreen,
      container: true,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
              child: TestId(
                TestIds.cameraOffCloseButton,
                merge: true,
                child: IconButton(
                  tooltip: 'Close',
                  onPressed: onClose,
                  icon: Icon(Icons.close_rounded, color: colors.onCamera),
                ),
              ),
            ),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Icon(
                        Icons.no_photography_outlined,
                        size: 56,
                        color: colors.onCameraMuted,
                      ),
                      const SizedBox(height: 20),
                      TestId(
                        TestIds.cameraOffTitleText,
                        child: Text(
                          title,
                          textAlign: TextAlign.center,
                          style: textTheme.titleMedium?.copyWith(
                            color: colors.onCamera,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TestId(
                        TestIds.cameraOffMessageText,
                        child: Text(
                          message,
                          textAlign: TextAlign.center,
                          style: textTheme.bodyMedium?.copyWith(
                            color: colors.onCameraMuted,
                          ),
                        ),
                      ),
                      const SizedBox(height: 26),
                      TestId(
                        TestIds.cameraOffSettingsButton,
                        merge: true,
                        child: FilledButton(
                          onPressed: onOpenSettings,
                          style: FilledButton.styleFrom(
                            backgroundColor: colors.onCamera,
                            foregroundColor: colors.cameraBackground,
                          ),
                          child: const Text('Open Android settings'),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: TestId(
                              TestIds.cameraOffGalleryButton,
                              merge: true,
                              child: OutlinedButton(
                                onPressed: onGallery,
                                style: _outlined(colors),
                                child: const Text('Gallery'),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TestId(
                              TestIds.cameraOffSampleButton,
                              merge: true,
                              child: OutlinedButton(
                                onPressed: onSample,
                                style: _outlined(colors),
                                child: const Text('Sample'),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The outlined look on black, which the usual theme does not cover.
  static ButtonStyle _outlined(AppColorSet colors) => OutlinedButton.styleFrom(
    foregroundColor: colors.onCamera,
    minimumSize: const Size.fromHeight(52),
    side: BorderSide(color: colors.onCameraMuted, width: AppSizes.borderWidth),
  );
}
