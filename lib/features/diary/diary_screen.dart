import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/app_colors.dart';
import '../../app/app_routes.dart';
import '../../app/app_theme.dart';
import '../../data/animal_models.dart';
import '../../data/diary_models.dart';
import '../../data/farm_models.dart';
import '../../data/farm_repository.dart';
import '../../shared/testing/test_id_wrapper.dart';
import '../../shared/testing/test_ids.dart';
import '../../shared/widgets/missing_item_screen.dart';
import 'diary_entry_form_screen.dart';
import 'photo_viewer_screen.dart';
import 'widgets/diary_entry_card.dart';

/// The diary of one crop or one animal group.
///
/// The same screen serves both. A harvested crop keeps its diary but turns
/// read-only: nothing can be added, changed or deleted, and only the photo
/// viewer still opens.
class DiaryScreen extends StatelessWidget {
  const DiaryScreen({
    super.key,
    required this.owner,
    required this.title,
    this.readOnly = false,
    this.missing = false,
  });

  final DiaryOwner owner;

  /// What the app bar says after "Diary · ".
  final String title;

  /// True for a harvested crop.
  final bool readOnly;

  /// True when the crop or group is gone.
  final bool missing;

  static const String emptyTitle = 'No diary entries yet.';
  static const String emptyMessage =
      'Add a note or photo to remember what you saw.';

  /// "3 entries · newest first", or "1 entry · newest first".
  static String countLine(int count) =>
      '${count == 1 ? '1 entry' : '$count entries'} · newest first';

  @override
  Widget build(BuildContext context) {
    if (missing) {
      return MissingItemScreen(
        message: owner.isCrop
            ? 'That crop no longer exists.'
            : 'That animal group no longer exists.',
        goTo: owner.isCrop ? AppRoutes.fields : AppRoutes.animals,
      );
    }

    final FarmRepository repository = context.watch<FarmRepository>();
    final List<DiaryEntry> entries = repository.diaryFor(owner);
    final AppColorSet colors = context.colors;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () => context.go(_backTo()),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: TestId(
          TestIds.diaryTitleText,
          child: Text(
            'Diary · $title${readOnly ? ' (harvested)' : ''}',
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
      floatingActionButton: readOnly
          ? null
          : TestId(
              TestIds.diaryNewEntryButton,
              merge: true,
              child: FloatingActionButton.extended(
                onPressed: () => _newEntry(context),
                icon: const Icon(Icons.add_rounded),
                label: const Text('New entry'),
              ),
            ),
      body: TestId(
        TestIds.diaryScreen,
        container: true,
        child: entries.isEmpty
            ? _Empty(readOnly: readOnly, onNew: () => _newEntry(context))
            : ListView(
                padding: const EdgeInsets.fromLTRB(
                  AppSizes.screenPadding,
                  4,
                  AppSizes.screenPadding,
                  96,
                ),
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 4, 4, 10),
                    child: TestId(
                      TestIds.diaryCountText,
                      child: Text(
                        countLine(entries.length),
                        style: textTheme.bodySmall?.copyWith(
                          color: colors.textMuted,
                        ),
                      ),
                    ),
                  ),
                  for (int i = 0; i < entries.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSizes.gap),
                      child: DiaryEntryCard(
                        entry: entries[i],
                        number: i + 1,
                        onOpen: readOnly
                            ? null
                            : () => _editEntry(context, entries[i]),
                        onOpenPhoto: (int at) =>
                            _openViewer(context, entries[i], at),
                      ),
                    ),
                ],
              ),
      ),
    );
  }

  /// Where the back arrow goes.
  String _backTo() => owner.isCrop
      ? AppRoutes.cropDetail(owner.fieldId ?? '', owner.id)
      : AppRoutes.groupDetail(owner.id);

  Future<void> _newEntry(BuildContext context) =>
      DiaryEntryFormScreen.open(context, owner: owner, title: title);

  Future<void> _editEntry(BuildContext context, DiaryEntry entry) =>
      DiaryEntryFormScreen.open(
        context,
        owner: owner,
        title: title,
        entryId: entry.id,
      );

  Future<void> _openViewer(BuildContext context, DiaryEntry entry, int at) =>
      PhotoViewerScreen.open(
        context,
        entryId: entry.id,
        startAt: at,
        ownerName: title,
        readOnly: readOnly,
      );
}

/// Shown when there is nothing in the diary yet.
class _Empty extends StatelessWidget {
  const _Empty({required this.readOnly, required this.onNew});

  final bool readOnly;
  final VoidCallback onNew;

  @override
  Widget build(BuildContext context) {
    final AppColorSet colors = context.colors;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return TestId(
      TestIds.diaryEmptyState,
      container: true,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(Icons.book_outlined, size: 48, color: colors.textMuted),
              const SizedBox(height: 16),
              Text(
                DiaryScreen.emptyTitle,
                textAlign: TextAlign.center,
                style: textTheme.titleMedium,
              ),
              const SizedBox(height: 6),
              Text(
                DiaryScreen.emptyMessage,
                textAlign: TextAlign.center,
                style: textTheme.bodyMedium?.copyWith(color: colors.textMuted),
              ),
              if (!readOnly) ...<Widget>[
                const SizedBox(height: 20),
                TestId(
                  TestIds.diaryEmptyNewButton,
                  merge: true,
                  child: FilledButton(
                    onPressed: onNew,
                    child: const Text('New entry'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A crop's diary.
///
/// It looks the crop up to name it, and when the crop is gone it checks
/// the field's past harvests: a harvested crop keeps its diary, read-only.
class CropDiaryScreen extends StatelessWidget {
  const CropDiaryScreen({
    super.key,
    required this.fieldId,
    required this.cropId,
  });

  final String fieldId;
  final String cropId;

  @override
  Widget build(BuildContext context) {
    final FarmRepository repository = context.watch<FarmRepository>();
    final DiaryOwner owner = DiaryOwner.crop(fieldId: fieldId, cropId: cropId);

    final Crop? crop = repository.cropById(fieldId, cropId);
    if (crop != null) return DiaryScreen(owner: owner, title: crop.name);

    final Field? field = repository.fieldById(fieldId);
    for (final Harvest harvest in field?.harvests ?? const <Harvest>[]) {
      if (harvest.cropId == cropId) {
        return DiaryScreen(owner: owner, title: harvest.name, readOnly: true);
      }
    }
    return DiaryScreen(owner: owner, title: '', missing: true);
  }
}

/// An animal group's diary.
class GroupDiaryScreen extends StatelessWidget {
  const GroupDiaryScreen({super.key, required this.groupId});

  final String groupId;

  @override
  Widget build(BuildContext context) {
    final FarmRepository repository = context.watch<FarmRepository>();
    final AnimalGroup? group = repository.groupById(groupId);
    final DiaryOwner owner = DiaryOwner.group(groupId);
    if (group == null) {
      return DiaryScreen(owner: owner, title: '', missing: true);
    }
    return DiaryScreen(owner: owner, title: group.name);
  }
}
