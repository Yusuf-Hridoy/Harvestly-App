import 'package:material_ui/material_ui.dart';

import '../../../app/app_colors.dart';
import '../../../app/app_theme.dart';
import '../../../shared/testing/test_id_wrapper.dart';
import '../../../shared/testing/test_ids.dart';

/// Where a diary photo is coming from.
enum PhotoSource { camera, gallery }

/// The small sheet behind the Add tile: camera or gallery.
class PhotoSourceSheet extends StatelessWidget {
  const PhotoSourceSheet({super.key});

  /// Shows the sheet. Null means it was closed without choosing.
  static Future<PhotoSource?> show(BuildContext context) =>
      showModalBottomSheet<PhotoSource>(
        context: context,
        builder: (BuildContext sheetContext) => const PhotoSourceSheet(),
      );

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;

    return TestId(
      TestIds.photoSourceSheet,
      container: true,
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
              child: Text('Add a photo', style: textTheme.titleMedium),
            ),
            const _Option(
              testId: TestIds.photoSourceCameraOption,
              label: 'Camera',
              icon: Icons.photo_camera_outlined,
              source: PhotoSource.camera,
            ),
            const _Option(
              testId: TestIds.photoSourceGalleryOption,
              label: 'Gallery',
              icon: Icons.photo_library_outlined,
              source: PhotoSource.gallery,
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

class _Option extends StatelessWidget {
  const _Option({
    required this.testId,
    required this.label,
    required this.icon,
    required this.source,
  });

  final String testId;
  final String label;
  final IconData icon;
  final PhotoSource source;

  @override
  Widget build(BuildContext context) {
    final AppColorSet colors = context.colors;

    return TestId(
      testId,
      merge: true,
      child: InkWell(
        onTap: () => Navigator.of(context).pop(source),
        child: Container(
          constraints: const BoxConstraints(minHeight: AppSizes.minTapTarget),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Row(
            children: <Widget>[
              Icon(icon, size: 20, color: colors.textMuted),
              const SizedBox(width: 14),
              Text(label, style: Theme.of(context).textTheme.bodyLarge),
            ],
          ),
        ),
      ),
    );
  }
}
