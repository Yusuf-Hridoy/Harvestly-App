import 'package:material_ui/material_ui.dart';

import '../../app/app_colors.dart';
import '../../app/app_theme.dart';
import '../../shared/testing/test_id_wrapper.dart';
import '../../shared/testing/test_ids.dart';

/// Explains why Harvestly wants the camera, before Android asks.
///
/// Android only shows its own pop-up once, so the user is told what it is
/// for first. Not now keeps the answer for later: nothing is asked, and
/// this sheet comes back next time.
class CameraExplainerSheet extends StatelessWidget {
  const CameraExplainerSheet({super.key});

  static const String title = 'Use the camera?';
  static const String body =
      'Harvestly uses the camera to take photos of leaves and for your '
      'diary. Next, Android will ask if Harvestly may use the camera.';

  /// Shows the sheet. True means carry on to Android's pop-up.
  static Future<bool> show(BuildContext context) async {
    final bool? carryOn = await showModalBottomSheet<bool>(
      context: context,
      builder: (BuildContext sheetContext) => const CameraExplainerSheet(),
    );
    return carryOn ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final AppColorSet colors = context.colors;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return TestId(
      TestIds.cameraExplainerSheet,
      container: true,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Container(
                    height: 44,
                    width: 44,
                    decoration: BoxDecoration(
                      color: colors.secondarySoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.photo_camera_outlined,
                      color: colors.onSecondarySoft,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: Text(title, style: textTheme.titleMedium)),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                body,
                style: textTheme.bodyMedium?.copyWith(color: colors.textMuted),
              ),
              const SizedBox(height: 20),
              TestId(
                TestIds.cameraExplainerContinueButton,
                merge: true,
                child: FilledButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  child: const Text('Continue'),
                ),
              ),
              const SizedBox(height: 8),
              TestId(
                TestIds.cameraExplainerNotNowButton,
                merge: true,
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                  ),
                  child: const Text('Not now'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
