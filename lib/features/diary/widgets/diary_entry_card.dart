import 'package:material_ui/material_ui.dart';

import '../../../app/app_colors.dart';
import '../../../app/app_theme.dart';
import '../../../data/diary_models.dart';
import '../../../data/leaf_check_rules.dart';
import '../../../shared/logic/date_text.dart';
import '../../../shared/testing/test_id_wrapper.dart';
import '../../../shared/testing/test_ids.dart';
import 'photo_thumb.dart';

/// One entry on the diary list.
///
/// The whole card opens the entry for editing, except the photos: tapping
/// one of those opens the viewer on that photo instead.
class DiaryEntryCard extends StatelessWidget {
  const DiaryEntryCard({
    super.key,
    required this.entry,
    required this.number,
    required this.onOpen,
    required this.onOpenPhoto,
    this.idFor,
  });

  final DiaryEntry entry;

  /// Where it sits on the list, counting from 1.
  final int number;

  /// Opens the entry. Null on a harvested crop, where nothing can change.
  final VoidCallback? onOpen;

  /// Opens the viewer on photo `index`, counting from 0.
  final void Function(int index) onOpenPhoto;

  /// Builds the test ID for a part of this card.
  ///
  /// Crop detail shows the newest two entries with IDs of their own, so
  /// they never clash with the cards on the Diary screen.
  final String Function(String part)? idFor;

  static const double thumbSize = 72;

  String _id(String part) => idFor?.call(part) ?? 'diary_entry_${number}_$part';

  @override
  Widget build(BuildContext context) {
    final AppColorSet colors = context.colors;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final LeafCheckRecord? leaf = entry.leafCheck;

    return TestId(
      idFor?.call('') ?? TestIds.diaryEntry(number),
      container: true,
      child: Card(
        child: InkWell(
          onTap: onOpen,
          borderRadius: BorderRadius.circular(AppSizes.cardRadius),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    TestId(
                      _id('date_text'),
                      child: Text(
                        DateText.dayMonthYear(entry.date),
                        style: textTheme.titleSmall,
                      ),
                    ),
                    if (leaf != null) ...<Widget>[
                      const SizedBox(width: 10),
                      Flexible(
                        child: TestId(
                          _id('leaf_chip'),
                          child: _LeafChip(record: leaf),
                        ),
                      ),
                    ],
                  ],
                ),
                if (entry.note.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 8),
                  TestId(
                    _id('note_text'),
                    child: Text(
                      entry.note,
                      style: textTheme.bodyMedium?.copyWith(color: colors.text),
                    ),
                  ),
                ],
                if (entry.photos.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 12),
                  Row(
                    children: <Widget>[
                      for (int i = 0; i < entry.photos.length; i++)
                        Padding(
                          padding: EdgeInsets.only(right: i == 2 ? 0 : 8),
                          child: TestId(
                            _id('photo_${i + 1}'),
                            merge: true,
                            child: InkWell(
                              onTap: () => onOpenPhoto(i),
                              borderRadius: BorderRadius.circular(10),
                              child: PhotoThumb(
                                photo: entry.photos[i],
                                size: thumbSize,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "Leaf spot · 82%", in warning colours unless the leaf looked fine.
class _LeafChip extends StatelessWidget {
  const _LeafChip({required this.record});

  final LeafCheckRecord record;

  @override
  Widget build(BuildContext context) {
    final AppColorSet colors = context.colors;
    final LeafResult result = LeafResult.fromId(record.result);
    final bool warn = result.needsCare;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: warn ? colors.surface : colors.secondarySoft,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: warn ? colors.warningText : colors.secondary,
          width: AppSizes.borderWidth,
        ),
      ),
      child: Text(
        LeafCheckRules.chipFor(record),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: warn ? colors.warningText : colors.onSecondarySoft,
        ),
      ),
    );
  }
}
