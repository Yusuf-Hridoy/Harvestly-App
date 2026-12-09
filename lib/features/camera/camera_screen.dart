import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/app_colors.dart';
import '../../app/app_theme.dart';
import '../../camera/camera_permission.dart';
import '../../camera/camera_service.dart';
import '../../camera/photo_picker.dart';
import '../../data/diary_models.dart';
import '../../data/farm_repository.dart';
import '../../shared/testing/test_id_wrapper.dart';
import '../../shared/testing/test_ids.dart';
import '../leaf_check/leaf_check_result_screen.dart';
import 'camera_explainer_sheet.dart';
import 'camera_off_screen.dart';
import 'sample_photos_sheet.dart';

/// What the camera is being opened for.
enum CameraMode {
  /// A leaf to check. The guide box shows and the result screen follows.
  leafCheck,

  /// A photo for a diary entry, handed back to the form.
  diaryPhoto,
}

/// The camera: a live preview, a shutter, and two ways round it.
///
/// It stays dark in both themes, because a half-lit preview is harder to
/// aim with than a black one.
class CameraScreen extends StatefulWidget {
  const CameraScreen({
    super.key,
    required this.mode,
    this.cropName,
    this.fieldId,
    this.cropId,
  });

  final CameraMode mode;

  /// The crop a leaf check is for, shown in the label at the top.
  final String? cropName;

  /// Which crop a leaf check belongs to, so the result can be saved to its
  /// diary. Both are null in diary photo mode.
  final String? fieldId;
  final String? cropId;

  static const String fillTheBox = 'Fill the box with one leaf';

  /// Runs the permission flow, then opens the camera.
  ///
  /// Returns the photo that was taken or chosen, or null when nothing was.
  /// In leaf check mode it returns null, because the result screen takes
  /// over from there.
  static Future<PhotoRef?> open(
    BuildContext context, {
    required CameraMode mode,
    String? cropName,
    String? fieldId,
    String? cropId,
  }) async {
    final CameraPermissionGate gate = context.read<CameraPermissionGate>();
    final CameraPermission permission = await gate.current();

    if (permission == CameraPermission.notAskedYet) {
      if (!context.mounted) return null;
      final bool carryOn = await CameraExplainerSheet.show(context);
      if (!carryOn) return null;
      // Set before starting, because starting the camera is what makes
      // Android put its pop-up up.
      await gate.markAsked();
    }

    if (!context.mounted) return null;
    return Navigator.of(context).push<PhotoRef>(
      MaterialPageRoute<PhotoRef>(
        builder: (BuildContext _) => CameraScreen(
          mode: mode,
          cropName: cropName,
          fieldId: fieldId,
          cropId: cropId,
        ),
      ),
    );
  }

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen>
    with WidgetsBindingObserver {
  CameraStart? _start;
  bool _flashOn = false;
  bool _busy = false;

  CameraService get _camera => context.read<CameraService>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _startCamera());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    // Reading the service through the context is not allowed once the
    // widget is going, so it was read while the frame was still up.
    _service?.stop();
    super.dispose();
  }

  /// Held so [dispose] can let the camera go without a context.
  CameraService? _service;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      // Another app may want the camera while Harvestly is away.
      _service?.stop();
      if (mounted) setState(() => _start = null);
    } else if (state == AppLifecycleState.resumed) {
      // Coming back from Android settings, the answer may have changed.
      _retryIfAllowed();
    }
  }

  /// Starts the camera again when it is worth trying.
  ///
  /// After a refusal the camera is not simply retried: asking the camera
  /// package to open is what makes Android put its pop-up up, and the app
  /// comes back to the front the moment that pop-up closes, so retrying
  /// would ask again and again. Android is asked first instead, and the
  /// preview only comes back once the answer is yes.
  Future<void> _retryIfAllowed() async {
    if (!mounted) return;
    if (_start == CameraStart.denied) {
      final CameraPermissionGate gate = context.read<CameraPermissionGate>();
      if (await gate.current() != CameraPermission.granted) return;
    }
    await _startCamera();
  }

  Future<void> _startCamera() async {
    if (!mounted) return;
    final CameraService camera = _camera;
    _service = camera;
    final CameraStart result = await camera.start();
    if (!mounted) return;
    setState(() {
      _start = result;
      _flashOn = camera.flashOn;
    });
  }

  void _close([PhotoRef? photo]) {
    if (!mounted) return;
    Navigator.of(context).pop(photo);
  }

  Future<void> _toggleFlash() async {
    final bool next = !_flashOn;
    await _camera.setFlash(next);
    if (!mounted) return;
    setState(() => _flashOn = next);
  }

  /// What to do once a picture exists, whatever it came from.
  Future<void> _use(PhotoRef photo) async {
    if (!mounted) return;
    if (widget.mode == CameraMode.diaryPhoto) {
      _close(photo);
      return;
    }

    // Leaf check: the result screen goes on top, so "Check another leaf"
    // comes straight back here.
    final bool leave = await LeafCheckResultScreen.open(
      context,
      photo: photo,
      fieldId: widget.fieldId ?? '',
      cropId: widget.cropId ?? '',
    );
    if (leave && mounted) _close();
  }

  Future<void> _shutter() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final File? shot = await _camera.takePicture();
      if (shot == null || !mounted) return;
      final PhotoRef? saved = await context.read<FarmRepository>().keepPhoto(
        shot,
      );
      if (saved == null || !mounted) return;
      await _use(saved);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _gallery() async {
    final PhotoPicker picker = context.read<PhotoPicker>();
    final FarmRepository repository = context.read<FarmRepository>();
    final File? picked = await picker.pickOne();
    // Backing out of the picker changes nothing and says nothing.
    if (picked == null || !mounted) return;
    final PhotoRef? saved = await repository.keepPhoto(picked);
    if (saved == null || !mounted) return;
    await _use(saved);
  }

  Future<void> _sample() async {
    final PhotoRef? picked = await SamplePhotosSheet.show(context);
    if (picked == null || !mounted) return;
    await _use(picked);
  }

  Future<void> _openSettings() async {
    await context.read<CameraPermissionGate>().openAppSettings();
  }

  @override
  Widget build(BuildContext context) {
    final AppColorSet colors = context.colors;
    final bool ready = _start == CameraStart.ready;
    final bool off =
        _start == CameraStart.denied || _start == CameraStart.failed;

    return Scaffold(
      backgroundColor: colors.cameraBackground,
      body: TestId(
        TestIds.cameraScreen,
        container: true,
        child: off
            ? CameraOffScreen(
                title: _start == CameraStart.denied
                    ? CameraOffScreen.refusedTitle
                    : CameraOffScreen.brokenTitle,
                message: CameraOffScreen.refusedMessage,
                onClose: _close,
                onOpenSettings: _openSettings,
                onGallery: _gallery,
                onSample: _sample,
              )
            : _liveCamera(colors, ready),
      ),
    );
  }

  Widget _liveCamera(AppColorSet colors, bool ready) {
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        TestId(
          TestIds.cameraPreview,
          container: true,
          child: ready ? _camera.preview() : const SizedBox.expand(),
        ),
        if (widget.mode == CameraMode.leafCheck) _guide(colors),
        SafeArea(
          child: Column(
            children: <Widget>[
              _topBar(colors),
              const Spacer(),
              _bottomBar(colors, ready),
            ],
          ),
        ),
        if (_busy)
          // The brief white flash of a picture being taken.
          IgnorePointer(child: Container(color: colors.onCamera)),
      ],
    );
  }

  Widget _guide(AppColorSet colors) {
    return SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 40),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TestId(
                TestIds.cameraGuideBox,
                container: true,
                child: Container(
                  width: 260,
                  height: 300,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: colors.onCamera, width: 3),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                CameraScreen.fillTheBox,
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: colors.onCamera),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _topBar(AppColorSet colors) {
    final String mode = widget.mode == CameraMode.leafCheck
        ? 'Leaf check${widget.cropName == null ? '' : ' · ${widget.cropName}'}'
        : 'Diary photo';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: <Widget>[
          TestId(
            TestIds.cameraCloseButton,
            merge: true,
            child: IconButton(
              tooltip: 'Close',
              onPressed: _close,
              icon: Icon(Icons.close_rounded, color: colors.onCamera),
            ),
          ),
          Expanded(
            child: TestId(
              TestIds.cameraModeText,
              child: Text(
                mode,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: colors.onCamera),
              ),
            ),
          ),
          TestId(
            TestIds.cameraFlashButton,
            merge: true,
            child: IconButton(
              // The label is the state, so a test can read the flash
              // without looking at the icon.
              tooltip: _flashOn ? 'Flash on' : 'Flash off',
              onPressed: _toggleFlash,
              icon: Icon(
                _flashOn ? Icons.flash_on_rounded : Icons.flash_off_rounded,
                color: colors.onCamera,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bottomBar(AppColorSet colors, bool ready) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          _SideButton(
            testId: TestIds.cameraGalleryButton,
            label: 'Gallery',
            icon: Icons.photo_library_outlined,
            onTap: _gallery,
          ),
          TestId(
            TestIds.cameraShutterButton,
            merge: true,
            child: InkWell(
              onTap: ready ? _shutter : null,
              customBorder: const CircleBorder(),
              child: Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: ready ? colors.onCamera : colors.onCameraMuted,
                  border: Border.all(color: colors.onCameraMuted, width: 4),
                ),
              ),
            ),
          ),
          _SideButton(
            testId: TestIds.cameraSampleButton,
            label: 'Sample',
            icon: Icons.collections_outlined,
            onTap: _sample,
          ),
        ],
      ),
    );
  }
}

/// Gallery and Sample, either side of the shutter.
class _SideButton extends StatelessWidget {
  const _SideButton({
    required this.testId,
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String testId;
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppColorSet colors = context.colors;

    return TestId(
      testId,
      merge: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          constraints: const BoxConstraints(
            minWidth: 72,
            minHeight: AppSizes.minTapTarget,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(icon, color: colors.onCamera),
              const SizedBox(height: 4),
              Text(
                label,
                style: Theme.of(context).textTheme.labelSmall
                    ?.copyWith(color: colors.onCamera),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
