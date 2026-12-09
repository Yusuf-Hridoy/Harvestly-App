import 'package:material_ui/material_ui.dart';

import '../../app/app_colors.dart';
import '../../app/app_theme.dart';
import '../../data/diary_models.dart';
import '../../data/leaf_check_rules.dart';
import '../../shared/testing/test_id_wrapper.dart';
import '../../shared/testing/test_ids.dart';

/// The four leaf pictures that ship with Harvestly.
///
/// They are here so a tester never has to point a phone at a real leaf to
/// get a known answer: each one always gives the same leaf check result.
class SamplePhotosSheet extends StatelessWidget {
  const SamplePhotosSheet({super.key});

  static const String title = 'Use a sample photo';
  static const String subtitle = 'Each sample always gives the same result.';

  /// The four samples, in the order they are shown, with their IDs.
  static const List<({String file, String testId})> samples =
      <({String file, String testId})>[
        (file: 'leaf_healthy.png', testId: TestIds.samplePhotoHealthyOption),
        (file: 'leaf_spot.png', testId: TestIds.samplePhotoSpotOption),
        (file: 'leaf_yellow.png', testId: TestIds.samplePhotoYellowOption),
        (file: 'leaf_pests.png', testId: TestIds.samplePhotoPestsOption),
      ];

  /// Shows the sheet. Null means it was closed without choosing.
  static Future<PhotoRef?> show(BuildContext context) =>
      showModalBottomSheet<PhotoRef>(
        context: context,
        isScrollControlled: true,
        builder: (BuildContext sheetContext) => const SamplePhotosSheet(),
      );

  @override
  Widget build(BuildContext context) {
    final AppColorSet colors = context.colors;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return TestId(
      TestIds.samplePhotosSheet,
      container: true,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(title, style: textTheme.titleMedium),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: textTheme.bodySmall?.copyWith(color: colors.textMuted),
              ),
              const SizedBox(height: 16),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 0.86,
                children: <Widget>[
                  for (final ({String file, String testId}) sample in samples)
                    _SampleTile(
                      testId: sample.testId,
                      file: sample.file,
                      label: LeafCheckRules.sampleLabels[sample.file] ?? '',
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SampleTile extends StatelessWidget {
  const _SampleTile({
    required this.testId,
    required this.file,
    required this.label,
  });

  final String testId;
  final String file;
  final String label;

  @override
  Widget build(BuildContext context) {
    final AppColorSet colors = context.colors;

    return TestId(
      testId,
      merge: true,
      child: InkWell(
        onTap: () => Navigator.of(context).pop(PhotoRef.sample(file)),
        borderRadius: BorderRadius.circular(AppSizes.cardRadius),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.asset(
                  'assets/samples/$file',
                  fit: BoxFit.cover,
                  width: double.infinity,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: colors.text),
            ),
          ],
        ),
      ),
    );
  }
}
