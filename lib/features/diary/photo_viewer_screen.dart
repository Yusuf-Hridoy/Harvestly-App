import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/app_colors.dart';
import '../../app/app_theme.dart';
import '../../data/diary_models.dart';
import '../../data/farm_repository.dart';
import '../../shared/logic/date_text.dart';
import '../../shared/testing/test_id_wrapper.dart';
import '../../shared/testing/test_ids.dart';
import '../../shared/widgets/app_snackbar.dart';
import '../../shared/widgets/confirm_dialog.dart';
import 'widgets/photo_thumb.dart';

/// One entry's photos, full screen and black in both themes.
///
/// Swipe sideways for the next photo, pinch or double-tap to zoom, and
/// swipe down to close. While a photo is zoomed in, a sideways drag moves
/// the photo rather than the page: see [_ZoomablePhoto].
class PhotoViewerScreen extends StatefulWidget {
  const PhotoViewerScreen({
    super.key,
    required this.entryId,
    required this.startAt,
    required this.ownerName,
    this.readOnly = false,
  });

  final String entryId;

  /// Which photo to open on, counting from 0.
  final int startAt;

  /// The crop or group name, shown under the photo.
  final String ownerName;

  /// True for a harvested crop: nothing can be deleted.
  final bool readOnly;

  static const String hint =
      'Swipe for next · Pinch or double-tap to zoom · Swipe down to close';

  /// How far a photo can be zoomed.
  static const double minZoom = 1;
  static const double maxZoom = 4;

  /// Where a double-tap takes it.
  static const double doubleTapZoom = 2.5;

  /// How far down a swipe has to go to close the viewer.
  static const double closeDrag = 110;

  static Future<void> open(
    BuildContext context, {
    required String entryId,
    required int startAt,
    required String ownerName,
    bool readOnly = false,
  }) => Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (BuildContext _) => PhotoViewerScreen(
        entryId: entryId,
        startAt: startAt,
        ownerName: ownerName,
        readOnly: readOnly,
      ),
    ),
  );

  @override
  State<PhotoViewerScreen> createState() => _PhotoViewerScreenState();
}

class _PhotoViewerScreenState extends State<PhotoViewerScreen> {
  late final PageController _pages = PageController(
    initialPage: widget.startAt,
  );
  late int _at = widget.startAt;

  /// How far the photo on screen is zoomed, so the page swipe knows
  /// whether to give way and a test can read it.
  double _zoom = PhotoViewerScreen.minZoom;

  /// Set the moment the viewer starts to close, so the last photo going
  /// cannot make it pop twice.
  bool _closing = false;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _close() {
    if (!mounted || _closing) return;
    _closing = true;
    Navigator.of(context).pop();
  }

  Future<void> _delete(DiaryEntry entry) async {
    final bool last = entry.photos.length == 1 && entry.note.trim().isEmpty;

    final bool confirmed = await ConfirmDialog.show(
      context,
      dialogTestId: TestIds.deletePhotoDialog,
      title: 'Delete this photo?',
      message: last
          ? 'This is the last photo, and the entry has no note, so the '
                'whole entry will be removed.'
          : "It will be removed from this entry. You can't undo this.",
      messageTestId: TestIds.deletePhotoDialogMessageText,
      cancelLabel: 'Cancel',
      cancelTestId: TestIds.deletePhotoDialogCancelButton,
      confirmLabel: 'Delete',
      confirmTestId: TestIds.deletePhotoDialogConfirmButton,
      destructive: true,
    );
    if (!confirmed || !mounted) return;

    final FarmRepository repository = context.read<FarmRepository>();
    final NavigatorState navigator = Navigator.of(context);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    await repository.removeDiaryPhotoAt(entryId: widget.entryId, at: _at);

    final DiaryEntry? left = repository.diaryEntryById(widget.entryId);
    if (left == null || left.photos.isEmpty) {
      if (!_closing) {
        _closing = true;
        navigator.pop();
      }
      AppSnackbar.showOn(messenger, last ? 'Entry deleted.' : 'Photo deleted.');
      return;
    }

    // Stay on the next photo, or the one before when this was the last.
    final int next = _at >= left.photos.length ? left.photos.length - 1 : _at;
    setState(() {
      _at = next;
      _zoom = PhotoViewerScreen.minZoom;
    });
    _pages.jumpToPage(next);
  }

  @override
  Widget build(BuildContext context) {
    final FarmRepository repository = context.watch<FarmRepository>();
    final DiaryEntry? entry = repository.diaryEntryById(widget.entryId);
    final AppColorSet colors = context.colors;

    if (entry == null || entry.photos.isEmpty || _closing) {
      // The entry went while the viewer was open.
      WidgetsBinding.instance.addPostFrameCallback((_) => _close());
      return Scaffold(backgroundColor: colors.cameraBackground);
    }

    final int count = entry.photos.length;
    final int at = _at.clamp(0, count - 1);

    return Scaffold(
      backgroundColor: colors.cameraBackground,
      body: TestId(
        TestIds.photoViewerScreen,
        container: true,
        child: SafeArea(
          child: Column(
            children: <Widget>[
              _topBar(colors, at: at, count: count, entry: entry),
              Expanded(
                child: GestureDetector(
                  // Only at 1x, so a drag on a zoomed photo moves the
                  // photo instead of closing the viewer.
                  onVerticalDragEnd: (DragEndDetails details) {
                    if (_zoom > PhotoViewerScreen.minZoom + 0.01) return;
                    if (details.primaryVelocity != null &&
                        details.primaryVelocity! > 300) {
                      _close();
                    }
                  },
                  child: PageView.builder(
                    controller: _pages,
                    itemCount: count,
                    // A zoomed photo keeps the drag for panning.
                    physics: _zoom > PhotoViewerScreen.minZoom + 0.01
                        ? const NeverScrollableScrollPhysics()
                        : const PageScrollPhysics(),
                    onPageChanged: (int page) => setState(() {
                      _at = page;
                      // Each photo starts again at 1x.
                      _zoom = PhotoViewerScreen.minZoom;
                    }),
                    itemBuilder: (BuildContext context, int index) =>
                        _ZoomablePhoto(
                          key: ValueKey<String>(
                            '${entry.id}-${entry.photos[index].value}-$index',
                          ),
                          photo: entry.photos[index],
                          number: index + 1,
                          onZoom: (double zoom) {
                            if ((zoom - _zoom).abs() < 0.01) return;
                            setState(() => _zoom = zoom);
                          },
                        ),
                  ),
                ),
              ),
              _dots(colors, at: at, count: count),
              _caption(colors, entry),
            ],
          ),
        ),
      ),
    );
  }

  Widget _topBar(
    AppColorSet colors, {
    required int at,
    required int count,
    required DiaryEntry entry,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: <Widget>[
          TestId(
            TestIds.photoViewerCloseButton,
            merge: true,
            child: IconButton(
              tooltip: 'Close',
              onPressed: _close,
              icon: Icon(Icons.close_rounded, color: colors.onCamera),
            ),
          ),
          Expanded(
            child: TestId(
              TestIds.photoViewerCounterText,
              child: Text(
                '${at + 1} of $count',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: colors.onCamera),
              ),
            ),
          ),
          if (widget.readOnly)
            const SizedBox(width: AppSizes.minTapTarget)
          else
            TestId(
              TestIds.photoViewerDeleteButton,
              merge: true,
              child: IconButton(
                tooltip: 'Delete photo',
                onPressed: () => _delete(entry),
                icon: Icon(Icons.delete_outline, color: colors.onCamera),
              ),
            ),
        ],
      ),
    );
  }

  Widget _dots(AppColorSet colors, {required int at, required int count}) {
    return TestId(
      TestIds.photoViewerDots,
      container: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            for (int i = 0; i < count; i++)
              Container(
                width: 8,
                height: 8,
                margin: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i == at ? colors.onCamera : colors.onCameraMuted,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _caption(AppColorSet colors, DiaryEntry entry) {
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
      child: Column(
        children: <Widget>[
          TestId(
            TestIds.photoViewerCaptionText,
            child: Text(
              '${DateText.dayMonthYear(entry.date)} · ${widget.ownerName}',
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(color: colors.onCamera),
            ),
          ),
          const SizedBox(height: 6),
          TestId(
            TestIds.photoViewerHintText,
            child: Text(
              PhotoViewerScreen.hint,
              textAlign: TextAlign.center,
              style: textTheme.labelSmall?.copyWith(
                color: colors.onCameraMuted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One photo that can be pinched, double-tapped and dragged about.
///
/// The zoom is told to the viewer, because the page swipe has to know
/// whether this photo is holding on to sideways drags.
class _ZoomablePhoto extends StatefulWidget {
  const _ZoomablePhoto({
    super.key,
    required this.photo,
    required this.number,
    required this.onZoom,
  });

  final PhotoRef photo;
  final int number;
  final void Function(double zoom) onZoom;

  @override
  State<_ZoomablePhoto> createState() => _ZoomablePhotoState();
}

class _ZoomablePhotoState extends State<_ZoomablePhoto> {
  final TransformationController _view = TransformationController();
  double _zoom = PhotoViewerScreen.minZoom;

  @override
  void initState() {
    super.initState();
    _view.addListener(_onChanged);
  }

  @override
  void dispose() {
    _view.removeListener(_onChanged);
    _view.dispose();
    super.dispose();
  }

  void _onChanged() {
    final double zoom = _view.value.getMaxScaleOnAxis();
    if ((zoom - _zoom).abs() < 0.01) return;
    setState(() => _zoom = zoom);
    widget.onZoom(zoom);
  }

  /// Double-tap goes in at the point that was tapped, and out again.
  void _doubleTap(TapDownDetails details) {
    if (_zoom > PhotoViewerScreen.minZoom + 0.01) {
      _view.value = Matrix4.identity();
      return;
    }
    const double to = PhotoViewerScreen.doubleTapZoom;
    final Offset at = details.localPosition;
    _view.value = Matrix4.identity()
      ..translateByDouble(-at.dx * (to - 1), -at.dy * (to - 1), 0, 1)
      ..scaleByDouble(to, to, to, 1);
  }

  @override
  Widget build(BuildContext context) {
    TapDownDetails? lastTap;

    return TestId(
      TestIds.photoViewerPage(widget.number),
      container: true,
      child: Semantics(
        // No zoom label is drawn, but a test can read how far in it is.
        value: '${_zoom.toStringAsFixed(1)}x',
        child: GestureDetector(
          onDoubleTapDown: (TapDownDetails details) => lastTap = details,
          onDoubleTap: () {
            final TapDownDetails? details = lastTap;
            if (details != null) _doubleTap(details);
          },
          child: InteractiveViewer(
            transformationController: _view,
            minScale: PhotoViewerScreen.minZoom,
            maxScale: PhotoViewerScreen.maxZoom,
            child: Center(
              child: PhotoThumb(
                photo: widget.photo,
                fit: BoxFit.contain,
                radius: 0,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
