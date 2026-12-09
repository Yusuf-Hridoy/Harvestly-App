import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/app_colors.dart';
import '../../app/app_theme.dart';
import '../../camera/photo_picker.dart';
import '../../data/diary_models.dart';
import '../../data/farm_repository.dart';
import '../../data/leaf_check_rules.dart';
import '../../shared/logic/app_clock.dart';
import '../../shared/logic/date_text.dart';
import '../../shared/testing/test_id_wrapper.dart';
import '../../shared/testing/test_ids.dart';
import '../../shared/widgets/app_snackbar.dart';
import '../../shared/widgets/confirm_dialog.dart';
import '../../shared/widgets/discard_changes.dart';
import '../camera/camera_screen.dart';
import 'widgets/photo_source_sheet.dart';
import 'widgets/photo_thumb.dart';

/// New diary entry and Edit diary entry. One screen does both.
///
/// Photos are copied into the account's folder as soon as they are taken
/// or picked, so the form holds real files. What that means for backing
/// out is handled carefully: a photo added in this visit is deleted on
/// discard, and a photo taken off is only really deleted once Save is
/// pressed.
class DiaryEntryFormScreen extends StatefulWidget {
  const DiaryEntryFormScreen({
    super.key,
    required this.owner,
    required this.ownerName,
    this.entryId,
  });

  final DiaryOwner owner;

  /// The crop or group name, used by the camera's label.
  final String ownerName;

  /// Null for a new entry.
  final String? entryId;

  /// How far back the date picker reaches.
  static const int daysBack = 365;

  static const String emptyError = 'Add a note or a photo.';

  /// Opens the form on top of whatever is showing.
  static Future<void> open(
    BuildContext context, {
    required DiaryOwner owner,
    required String title,
    String? entryId,
  }) => Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (BuildContext _) => DiaryEntryFormScreen(
        owner: owner,
        ownerName: title,
        entryId: entryId,
      ),
    ),
  );

  @override
  State<DiaryEntryFormScreen> createState() => _DiaryEntryFormScreenState();
}

class _DiaryEntryFormScreenState extends State<DiaryEntryFormScreen> {
  final TextEditingController _note = TextEditingController();

  late DateTime _date = AppClock.today();
  List<PhotoRef> _photos = <PhotoRef>[];
  LeafCheckRecord? _leafCheck;
  String? _noteError;

  /// Photos copied in during this visit, deleted again if the user backs
  /// out without saving.
  final List<PhotoRef> _addedHere = <PhotoRef>[];

  String _startNote = '';
  late DateTime _startDate = AppClock.today();
  List<PhotoRef> _startPhotos = <PhotoRef>[];
  bool _loaded = false;

  bool get _isEdit => widget.entryId != null;
  bool get _hasRoom => _photos.length < DiaryEntry.maxPhotos;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _loadOnce(FarmRepository repository) {
    if (_loaded) return;
    _loaded = true;
    final String? id = widget.entryId;
    if (id == null) return;
    final DiaryEntry? entry = repository.diaryEntryById(id);
    if (entry == null) return;

    _note.text = entry.note;
    _date = entry.date;
    _photos = List<PhotoRef>.of(entry.photos);
    _leafCheck = entry.leafCheck;
    _startNote = _note.text;
    _startDate = _date;
    _startPhotos = List<PhotoRef>.of(_photos);
  }

  bool get _hasChanges =>
      _note.text != _startNote ||
      _date != _startDate ||
      _photoList(_photos) != _photoList(_startPhotos);

  /// The photos as one piece of text, so two lists are easy to compare.
  static String _photoList(List<PhotoRef> photos) =>
      photos.map((PhotoRef photo) => photo.value).join('|');

  Future<void> _pickDate() async {
    final DateTime today = AppClock.today();
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: today.subtract(
        const Duration(days: DiaryEntryFormScreen.daysBack),
      ),
      lastDate: today,
      helpText: 'Entry date',
    );
    if (picked != null && mounted) {
      setState(() => _date = AppClock.dateOnly(picked));
    }
  }

  Future<void> _addFromCamera() async {
    final PhotoRef? photo = await CameraScreen.open(
      context,
      mode: CameraMode.diaryPhoto,
      cropName: widget.ownerName,
    );
    if (photo == null || !mounted) return;
    setState(() {
      _photos = <PhotoRef>[..._photos, photo];
      _addedHere.add(photo);
      _noteError = null;
    });
  }

  Future<void> _addFromGallery() async {
    final PhotoPicker picker = context.read<PhotoPicker>();
    final FarmRepository repository = context.read<FarmRepository>();
    final int room = DiaryEntry.maxPhotos - _photos.length;
    final List<File> picked = await picker.pickMany(room);
    if (picked.isEmpty || !mounted) return;

    final List<PhotoRef> added = <PhotoRef>[];
    for (final File file in picked.take(room)) {
      final PhotoRef? saved = await repository.keepPhoto(file);
      if (saved != null) added.add(saved);
    }
    if (added.isEmpty || !mounted) return;
    setState(() {
      _photos = <PhotoRef>[..._photos, ...added];
      _addedHere.addAll(added);
      _noteError = null;
    });
  }

  Future<void> _addPhoto() async {
    final PhotoSource? source = await PhotoSourceSheet.show(context);
    if (source == null || !mounted) return;
    if (source == PhotoSource.camera) {
      await _addFromCamera();
    } else {
      await _addFromGallery();
    }
  }

  /// Takes a photo off the form. The file waits until Save.
  void _removePhoto(int at) {
    setState(() {
      _photos = <PhotoRef>[
        for (int i = 0; i < _photos.length; i++)
          if (i != at) _photos[i],
      ];
    });
  }

  Future<void> _save() async {
    final String note = _note.text.trim();
    if (note.isEmpty && _photos.isEmpty) {
      setState(() => _noteError = DiaryEntryFormScreen.emptyError);
      return;
    }

    final FarmRepository repository = context.read<FarmRepository>();
    final NavigatorState navigator = Navigator.of(context);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final String? id = widget.entryId;

    if (id == null) {
      await repository.addDiaryEntry(
        owner: widget.owner,
        date: _date,
        note: note,
        photos: _photos,
      );
    } else {
      await repository.editDiaryEntry(
        entryId: id,
        date: _date,
        note: note,
        photos: _photos,
      );
    }

    navigator.pop();
    AppSnackbar.showOn(
      messenger,
      id == null ? 'Entry added.' : 'Entry updated.',
    );
  }

  Future<void> _delete() async {
    final String? id = widget.entryId;
    if (id == null) return;

    final bool confirmed = await ConfirmDialog.show(
      context,
      dialogTestId: TestIds.deleteEntryDialog,
      title: 'Delete this entry?',
      message:
          "This entry and its photos will be removed. You can't undo "
          'this.',
      messageTestId: TestIds.deleteEntryDialogMessageText,
      cancelLabel: 'Cancel',
      cancelTestId: TestIds.deleteEntryDialogCancelButton,
      confirmLabel: 'Delete',
      confirmTestId: TestIds.deleteEntryDialogConfirmButton,
      destructive: true,
    );
    if (!confirmed || !mounted) return;

    final FarmRepository repository = context.read<FarmRepository>();
    final NavigatorState navigator = Navigator.of(context);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    await repository.deleteDiaryEntry(id);
    navigator.pop();
    AppSnackbar.showOn(messenger, 'Entry deleted.');
  }

  /// Leaves the form, asking first when something was changed.
  ///
  /// Anything added in this visit is deleted, because it was never saved.
  /// Anything taken off is left alone, because it still belongs to the
  /// entry as it stands.
  Future<void> _leave() async {
    if (_hasChanges && !await DiscardChanges.confirm(context)) return;
    if (!mounted) return;
    final FarmRepository repository = context.read<FarmRepository>();
    final NavigatorState navigator = Navigator.of(context);
    final List<PhotoRef> going = List<PhotoRef>.of(_addedHere);
    navigator.pop();
    for (final PhotoRef photo in going) {
      await repository.dropUnsavedPhoto(photo);
    }
  }

  @override
  Widget build(BuildContext context) {
    final FarmRepository repository = context.watch<FarmRepository>();
    _loadOnce(repository);

    final AppColorSet colors = context.colors;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final LeafCheckRecord? leaf = _leafCheck;

    return PopScope<Object?>(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (didPop) return;
        _leave();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Back',
            onPressed: _leave,
            icon: const Icon(Icons.arrow_back_rounded),
          ),
          title: TestId(
            TestIds.diaryFormTitleText,
            child: Text(_isEdit ? 'Edit diary entry' : 'New diary entry'),
          ),
        ),
        body: TestId(
          TestIds.diaryFormScreen,
          container: true,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSizes.screenPadding,
              8,
              AppSizes.screenPadding,
              28,
            ),
            children: <Widget>[
              const _Label(text: 'Date'),
              TestId(
                TestIds.diaryFormDateInput,
                merge: true,
                child: OutlinedButton.icon(
                  onPressed: _pickDate,
                  icon: const Icon(Icons.calendar_today_outlined, size: 18),
                  label: Text(DateText.dayMonthYear(_date)),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                    alignment: Alignment.centerLeft,
                  ),
                ),
              ),
              if (leaf != null) ...<Widget>[
                const SizedBox(height: 10),
                TestId(
                  TestIds.diaryFormLeafChip,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: colors.secondarySoft,
                      borderRadius: BorderRadius.circular(
                        AppSizes.controlRadius,
                      ),
                    ),
                    child: Text(
                      LeafCheckRules.chipFor(leaf),
                      style: textTheme.bodySmall?.copyWith(
                        color: colors.onSecondarySoft,
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              const _Label(text: 'Note'),
              TestId(
                TestIds.diaryFormNoteInput,
                child: TextField(
                  controller: _note,
                  maxLines: 4,
                  maxLength: DiaryEntry.maxNote,
                  buildCounter: _noCounter,
                  decoration: const InputDecoration(
                    hintText: 'What did you see?',
                  ),
                  onChanged: (String _) => setState(() => _noteError = null),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(2, 4, 0, 0),
                child: TestId(
                  TestIds.diaryFormNoteCounterText,
                  child: Text(
                    '${_note.text.characters.length}/${DiaryEntry.maxNote}',
                    style: textTheme.bodySmall?.copyWith(
                      color: colors.textMuted,
                    ),
                  ),
                ),
              ),
              _ErrorLine(
                testId: TestIds.diaryFormNoteErrorText,
                message: _noteError,
              ),
              const SizedBox(height: 18),
              TestId(
                TestIds.diaryFormPhotosCountText,
                child: Text(
                  'Photos · ${_photos.length} of ${DiaryEntry.maxPhotos}',
                  style: textTheme.titleSmall,
                ),
              ),
              const SizedBox(height: 10),
              _photoRow(colors),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  Expanded(
                    child: TestId(
                      TestIds.diaryFormCameraButton,
                      merge: true,
                      child: OutlinedButton.icon(
                        onPressed: _hasRoom ? _addFromCamera : null,
                        icon: const Icon(Icons.photo_camera_outlined, size: 18),
                        label: const Text('Camera'),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(48),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TestId(
                      TestIds.diaryFormGalleryButton,
                      merge: true,
                      child: OutlinedButton.icon(
                        onPressed: _hasRoom ? _addFromGallery : null,
                        icon: const Icon(
                          Icons.photo_library_outlined,
                          size: 18,
                        ),
                        label: const Text('Gallery'),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(48),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              TestId(
                TestIds.diaryFormSaveButton,
                merge: true,
                child: FilledButton(
                  onPressed: _save,
                  child: const Text('Save entry'),
                ),
              ),
              const SizedBox(height: 10),
              TestId(
                TestIds.diaryFormCancelButton,
                merge: true,
                child: OutlinedButton(
                  onPressed: _leave,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                  ),
                  child: const Text('Cancel'),
                ),
              ),
              if (_isEdit) ...<Widget>[
                const SizedBox(height: 24),
                TestId(
                  TestIds.diaryFormDeleteButton,
                  merge: true,
                  child: OutlinedButton.icon(
                    onPressed: _delete,
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Delete entry'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: colors.error,
                      minimumSize: const Size.fromHeight(52),
                      side: BorderSide(
                        color: colors.error,
                        width: AppSizes.borderWidth,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _photoRow(AppColorSet colors) {
    const double tile = 92;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        for (int i = 0; i < _photos.length; i++)
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: SizedBox(
              width: tile,
              height: tile,
              child: Stack(
                children: <Widget>[
                  TestId(
                    TestIds.diaryFormPhoto(i + 1),
                    container: true,
                    child: PhotoThumb(photo: _photos[i], size: tile),
                  ),
                  Positioned(
                    top: -6,
                    right: -6,
                    child: TestId(
                      TestIds.diaryFormPhotoRemove(i + 1),
                      merge: true,
                      child: IconButton(
                        tooltip: 'Remove photo',
                        iconSize: 18,
                        visualDensity: VisualDensity.compact,
                        style: IconButton.styleFrom(
                          backgroundColor: colors.surface,
                        ),
                        onPressed: () => _removePhoto(i),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (_hasRoom) AddPhotoTile(size: tile, onTap: _addPhoto),
      ],
    );
  }

  /// Hides Flutter's own counter; the form shows one with an ID.
  static Widget? _noCounter(
    BuildContext context, {
    required int currentLength,
    required bool isFocused,
    required int? maxLength,
  }) => null;
}

class _Label extends StatelessWidget {
  const _Label({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 0, 0, 8),
      child: Text(text, style: Theme.of(context).textTheme.titleSmall),
    );
  }
}

class _ErrorLine extends StatelessWidget {
  const _ErrorLine({required this.testId, required this.message});

  final String testId;
  final String? message;

  @override
  Widget build(BuildContext context) {
    final String? text = message;
    if (text == null) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 6, 0, 0),
      child: TestId(
        testId,
        child: Text(
          text,
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: context.colors.error),
        ),
      ),
    );
  }
}
