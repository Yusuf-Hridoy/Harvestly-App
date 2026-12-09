import 'dart:io';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/app_colors.dart';
import '../../app/app_routes.dart';
import '../../app/app_theme.dart';
import '../../data/diary_models.dart';
import '../../data/farm_repository.dart';
import '../../data/leaf_check_rules.dart';
import '../../shared/logic/app_clock.dart';
import '../../shared/testing/test_id_wrapper.dart';
import '../../shared/testing/test_ids.dart';
import '../../shared/widgets/app_snackbar.dart';
import '../../shared/widgets/confirm_dialog.dart';
import '../diary/widgets/photo_thumb.dart';

/// What the result screen was closed by.
enum LeafResultExit {
  /// Check another leaf: go back to the camera.
  again,

  /// Saved or discarded: the camera should close too.
  leave,
}

/// What a leaf check decided, and what to do about it.
///
/// Leaf check is practice, not plant advice. The answer comes from fixed
/// rules, so the same photo always says the same thing.
class LeafCheckResultScreen extends StatefulWidget {
  const LeafCheckResultScreen({
    super.key,
    required this.photo,
    required this.fieldId,
    required this.cropId,
  });

  /// The photo being checked.
  final PhotoRef photo;

  final String fieldId;
  final String cropId;

  static const String disclaimer = 'Practice result. Not real plant advice.';
  static const String checkingText = 'Checking your leaf…';

  /// Opens the result on top of the camera.
  ///
  /// True means the camera should close as well, which is what saving or
  /// discarding asks for.
  static Future<bool> open(
    BuildContext context, {
    required PhotoRef photo,
    required String fieldId,
    required String cropId,
  }) async {
    final LeafResultExit? exit = await Navigator.of(context)
        .push<LeafResultExit>(
          MaterialPageRoute<LeafResultExit>(
            builder: (BuildContext _) => LeafCheckResultScreen(
              photo: photo,
              fieldId: fieldId,
              cropId: cropId,
            ),
          ),
        );
    return exit == LeafResultExit.leave;
  }

  @override
  State<LeafCheckResultScreen> createState() => _LeafCheckResultScreenState();
}

class _LeafCheckResultScreenState extends State<LeafCheckResultScreen> {
  LeafCheckRecord? _record;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _check();
  }

  /// Works out the answer, after a wait the user can see.
  ///
  /// The wait is on purpose: it gives a test something real to wait for,
  /// and it stops the answer appearing so fast it looks fake.
  Future<void> _check() async {
    final LeafCheckRecord record = await _decide();
    await Future<void>.delayed(LeafCheckRules.checkingWait);
    if (!mounted) return;
    setState(() => _record = record);
  }

  Future<LeafCheckRecord> _decide() async {
    final LeafCheckRecord? sample = LeafCheckRules.forSample(widget.photo);
    if (sample != null) return sample;

    final FarmRepository repository = context.read<FarmRepository>();
    final String? accountId = repository.accountId;
    if (accountId == null) {
      return const LeafCheckRecord(result: 'healthy', confidence: 60);
    }
    try {
      final File file = await repository.photos.fileFor(
        accountId,
        widget.photo,
      );
      return LeafCheckRules.forBytes(await file.readAsBytes());
    } catch (_) {
      // A photo that cannot be read gets the gentlest answer rather than
      // an error screen.
      return const LeafCheckRecord(result: 'healthy', confidence: 60);
    }
  }

  /// Throws away a photo that was never saved to an entry.
  Future<void> _dropPhoto() async {
    if (!widget.photo.isFile) return;
    await context.read<FarmRepository>().dropUnsavedPhoto(widget.photo);
  }

  Future<void> _save() async {
    final LeafCheckRecord? record = _record;
    if (record == null || _saving) return;
    setState(() => _saving = true);

    final FarmRepository repository = context.read<FarmRepository>();
    final NavigatorState navigator = Navigator.of(context);
    final GoRouter router = GoRouter.of(context);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);

    await repository.addDiaryEntry(
      owner: DiaryOwner.crop(fieldId: widget.fieldId, cropId: widget.cropId),
      date: AppClock.today(),
      note: LeafCheckRules.noteFor(record),
      photos: <PhotoRef>[widget.photo],
      leafCheck: record,
    );

    navigator.pop(LeafResultExit.leave);
    router.go(AppRoutes.cropDiary(widget.fieldId, widget.cropId));
    AppSnackbar.showOn(messenger, 'Saved to diary.');
  }

  Future<void> _again() async {
    await _dropPhoto();
    if (!mounted) return;
    Navigator.of(context).pop(LeafResultExit.again);
  }

  /// Leaving without saving asks first, because the photo goes with it.
  Future<void> _leave() async {
    final bool discard = await ConfirmDialog.show(
      context,
      dialogTestId: TestIds.discardLeafCheckDialog,
      title: 'Discard this leaf check?',
      cancelLabel: 'Keep',
      cancelTestId: TestIds.discardLeafCheckDialogKeepButton,
      confirmLabel: 'Discard',
      confirmTestId: TestIds.discardLeafCheckDialogDiscardButton,
      destructive: true,
    );
    if (!discard) return;
    await _dropPhoto();
    if (!mounted) return;
    Navigator.of(context).pop(LeafResultExit.leave);
  }

  @override
  Widget build(BuildContext context) {
    final LeafCheckRecord? record = _record;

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
          title: const Text('Leaf check'),
        ),
        body: TestId(
          TestIds.leafResultScreen,
          container: true,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSizes.screenPadding,
              8,
              AppSizes.screenPadding,
              28,
            ),
            children: <Widget>[
              TestId(
                TestIds.leafResultPhoto,
                container: true,
                child: AspectRatio(
                  aspectRatio: 1,
                  child: PhotoThumb(photo: widget.photo, radius: 16),
                ),
              ),
              const SizedBox(height: AppSizes.gap),
              if (record == null) const _Checking() else _ResultCard(record),
              if (record != null) ...<Widget>[
                const SizedBox(height: 12),
                TestId(
                  TestIds.leafResultDisclaimerText,
                  child: Text(
                    LeafCheckResultScreen.disclaimer,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: context.colors.textMuted),
                  ),
                ),
                const SizedBox(height: 22),
                TestId(
                  TestIds.leafResultSaveButton,
                  merge: true,
                  child: FilledButton.icon(
                    onPressed: _saving ? null : _save,
                    icon: const Icon(Icons.book_outlined),
                    label: const Text('Save to diary'),
                  ),
                ),
                const SizedBox(height: 10),
                TestId(
                  TestIds.leafResultAgainButton,
                  merge: true,
                  child: OutlinedButton.icon(
                    onPressed: _again,
                    icon: const Icon(Icons.photo_camera_outlined),
                    label: const Text('Check another leaf'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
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
}

/// The spinner that shows while the answer is being worked out.
class _Checking extends StatelessWidget {
  const _Checking();

  @override
  Widget build(BuildContext context) {
    final AppColorSet colors = context.colors;

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 36),
        child: Column(
          children: <Widget>[
            TestId(
              TestIds.leafResultCheckingIndicator,
              container: true,
              child: CircularProgressIndicator(color: colors.secondary),
            ),
            const SizedBox(height: 16),
            Text(
              LeafCheckResultScreen.checkingText,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: colors.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}

/// The answer: what it is, how sure, and what to do.
class _ResultCard extends StatelessWidget {
  const _ResultCard(this.record);

  final LeafCheckRecord record;

  @override
  Widget build(BuildContext context) {
    final AppColorSet colors = context.colors;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final LeafResult result = LeafResult.fromId(record.result);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: TestId(
                    TestIds.leafResultTitleText,
                    child: Text(result.title, style: textTheme.headlineSmall),
                  ),
                ),
                const SizedBox(width: 8),
                TestId(
                  TestIds.leafResultTagChip,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: result.needsCare
                          ? colors.surface
                          : colors.secondarySoft,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: result.needsCare
                            ? colors.warningText
                            : colors.secondary,
                        width: AppSizes.borderWidth,
                      ),
                    ),
                    child: Text(
                      result.tag,
                      style: textTheme.labelLarge?.copyWith(
                        color: result.needsCare
                            ? colors.warningText
                            : colors.onSecondarySoft,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'How sure',
                    style: textTheme.bodyMedium?.copyWith(
                      color: colors.textMuted,
                    ),
                  ),
                ),
                TestId(
                  TestIds.leafResultConfidenceText,
                  child: Text(
                    '${record.confidence}%',
                    style: textTheme.titleSmall,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TestId(
              TestIds.leafResultConfidenceBar,
              container: true,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: record.confidence / 100,
                  minHeight: 8,
                  backgroundColor: colors.secondarySoft,
                  color: colors.secondary,
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text('What to do', style: textTheme.titleSmall),
            const SizedBox(height: 8),
            for (int i = 0; i < result.advice.length; i++)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.only(top: 6, right: 10),
                      child: Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: colors.secondary,
                        ),
                      ),
                    ),
                    Expanded(
                      child: TestId(
                        TestIds.leafResultAdvice(i + 1),
                        child: Text(
                          result.advice[i],
                          style: textTheme.bodyMedium,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
