import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/app_colors.dart';
import '../../../app/app_theme.dart';
import '../../../data/diary_models.dart';
import '../../../data/farm_repository.dart';
import '../../../shared/testing/test_id_wrapper.dart';
import '../../../shared/testing/test_ids.dart';

/// One diary photo, however it is stored.
///
/// A sample comes out of the app's own assets and can never go missing. A
/// photo the app saved is read off the disk, and if it is not there any
/// more a grey "Photo missing" tile takes its place rather than a crash: a
/// phone can run out of room, or someone can clear the app's files.
class PhotoThumb extends StatelessWidget {
  const PhotoThumb({
    super.key,
    required this.photo,
    this.size,
    this.fit = BoxFit.cover,
    this.radius = 10,
  });

  final PhotoRef photo;

  /// A square of this size. Null fills whatever space there is.
  final double? size;

  final BoxFit fit;
  final double radius;

  static const String missingText = 'Photo missing';

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        width: size,
        height: size,
        child: photo.isAsset ? _asset() : _file(context),
      ),
    );
  }

  Widget _asset() => Image.asset(
    photo.assetPath,
    fit: fit,
    errorBuilder: (BuildContext context, Object _, StackTrace? _) =>
        _MissingTile(size: size),
  );

  Widget _file(BuildContext context) {
    final FarmRepository repository = context.read<FarmRepository>();
    final String? accountId = repository.accountId;
    if (accountId == null) return _MissingTile(size: size);

    return FutureBuilder<File>(
      future: repository.photos.fileFor(accountId, photo),
      builder: (BuildContext context, AsyncSnapshot<File> snapshot) {
        final File? file = snapshot.data;
        if (file == null) {
          // Still looking it up: a plain box, so nothing jumps about.
          return const SizedBox.expand();
        }
        if (!file.existsSync()) return _MissingTile(size: size);
        return Image.file(
          file,
          fit: fit,
          errorBuilder: (BuildContext context, Object _, StackTrace? _) =>
              _MissingTile(size: size),
        );
      },
    );
  }
}

/// What shows when a photo file is not on the phone any more.
class _MissingTile extends StatelessWidget {
  const _MissingTile({this.size});

  final double? size;

  @override
  Widget build(BuildContext context) {
    final AppColorSet colors = context.colors;
    final bool small = (size ?? 0) > 0 && (size ?? 0) < 90;

    return TestId(
      TestIds.photoMissingTile,
      container: true,
      child: Container(
        color: colors.border,
        alignment: Alignment.center,
        padding: const EdgeInsets.all(4),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Icon(
              Icons.image_not_supported_outlined,
              size: small ? 18 : 26,
              color: colors.textMuted,
            ),
            if (!small) ...<Widget>[
              const SizedBox(height: 4),
              Text(
                PhotoThumb.missingText,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.labelSmall
                    ?.copyWith(color: colors.textMuted),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The square tile that opens the camera or the gallery on the entry form.
class AddPhotoTile extends StatelessWidget {
  const AddPhotoTile({super.key, required this.size, required this.onTap});

  final double size;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final AppColorSet colors = context.colors;

    return TestId(
      TestIds.diaryFormAddPhotoTile,
      merge: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: colors.border,
              width: AppSizes.borderWidth,
            ),
          ),
          child: Icon(Icons.add_a_photo_outlined, color: colors.textMuted),
        ),
      ),
    );
  }
}
