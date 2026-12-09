import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'diary_models.dart';

/// Where diary photos live on the phone.
///
/// Everything goes in the app's own documents folder, under
/// `photos/<account id>/`, never in shared storage: nothing Harvestly takes
/// shows up in the phone's gallery, and uninstalling takes it all with it.
/// Each account has its own folder, so one account can never see another's
/// pictures.
class PhotoStore {
  // ignore: prefer_initializing_formals
  PhotoStore({Directory? root}) : _root = root;

  /// The folder inside the documents folder that holds every account.
  static const String folderName = 'photos';

  /// Set in tests to a temporary folder. In the app it is read once from
  /// path_provider and kept.
  Directory? _root;

  /// The documents folder, asked for once.
  Future<Directory> rootFolder() async =>
      _root ??= await getApplicationDocumentsDirectory();

  /// This account's photo folder, made if it is not there yet.
  Future<Directory> folderFor(String accountId) async {
    final Directory root = await rootFolder();
    final Directory folder = Directory(
      '${root.path}${Platform.pathSeparator}$folderName'
      '${Platform.pathSeparator}$accountId',
    );
    if (!folder.existsSync()) await folder.create(recursive: true);
    return folder;
  }

  /// Where one saved photo sits. Only call it for a `file:` photo.
  Future<File> fileFor(String accountId, PhotoRef photo) async {
    final Directory folder = await folderFor(accountId);
    return File('${folder.path}${Platform.pathSeparator}${photo.fileName}');
  }

  /// Whether a saved photo is really there.
  ///
  /// A photo can go missing: the phone ran out of room, or someone cleared
  /// the app's files. The screens show a grey tile instead of crashing.
  Future<bool> exists(String accountId, PhotoRef photo) async {
    if (!photo.isFile) return true;
    return (await fileFor(accountId, photo)).exists();
  }

  /// Copies a picture into the account's folder and returns how to find it.
  ///
  /// The source is left alone: a camera shot lands in a cache folder and a
  /// gallery pick belongs to the user, so neither is moved.
  Future<PhotoRef> copyIn(String accountId, File source) async {
    final Directory folder = await folderFor(accountId);
    final String name = newName(source.path);
    await source.copy('${folder.path}${Platform.pathSeparator}$name');
    return PhotoRef.file(name);
  }

  /// Removes one saved photo. A sample has no file, so nothing happens.
  Future<void> delete(String accountId, PhotoRef photo) async {
    if (!photo.isFile) return;
    try {
      final File file = await fileFor(accountId, photo);
      if (file.existsSync()) await file.delete();
    } catch (error) {
      debugPrint('Harvestly photos: could not delete $photo ($error)');
    }
  }

  /// Removes a list of photos, ignoring the ones that are not files.
  Future<void> deleteAll(String accountId, Iterable<PhotoRef> photos) async {
    for (final PhotoRef photo in photos) {
      await delete(accountId, photo);
    }
  }

  /// Throws away everything this account has saved, folder and all.
  ///
  /// Reset demo data uses this, because the sample entries only use
  /// pictures that ship with the app and need no files at all.
  Future<void> deleteAccountFolder(String accountId) async {
    try {
      final Directory folder = await folderFor(accountId);
      if (folder.existsSync()) await folder.delete(recursive: true);
    } catch (error) {
      debugPrint('Harvestly photos: could not clear $accountId ($error)');
    }
  }

  /// Deletes any file in this account's folder that no entry points at.
  ///
  /// A photo can be left behind when the app is killed between taking a
  /// picture and saving the entry. This runs at start-up, so those never
  /// pile up. It returns how many it removed, which the tests check.
  Future<int> removeOrphans(String accountId, Iterable<PhotoRef> keep) async {
    final Set<String> wanted = <String>{
      for (final PhotoRef photo in keep)
        if (photo.isFile) photo.fileName,
    };
    int removed = 0;
    try {
      final Directory folder = await folderFor(accountId);
      for (final FileSystemEntity entity in folder.listSync()) {
        if (entity is! File) continue;
        final String name = entity.path.split(Platform.pathSeparator).last;
        if (wanted.contains(name)) continue;
        await entity.delete();
        removed++;
      }
    } catch (error) {
      debugPrint('Harvestly photos: could not tidy $accountId ($error)');
    }
    return removed;
  }

  /// A name nothing else will have, keeping the original ending.
  static String newName(String sourcePath) {
    final String ending = sourcePath.contains('.')
        ? sourcePath.split('.').last.toLowerCase()
        : 'jpg';
    final String safe = ending.length <= 4 ? ending : 'jpg';
    final int stamp = DateTime.now().millisecondsSinceEpoch;
    final int extra = Random().nextInt(1 << 20);
    return 'photo-$stamp-$extra.$safe';
  }
}
