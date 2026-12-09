import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:harvestly/data/farm_repository.dart';
import 'package:harvestly/data/farm_storage.dart';
import 'package:harvestly/data/photo_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What happens to photo files when an account is opened.
///
/// A normal load tidies up files no entry points at. A recovery must not:
/// the saved data was parked under the backup key and can still be put
/// back, so its pictures have to stay on the phone.
const String email = 'farmer@harvestly.app';
const String accountId = 'farmer';

late Directory root;
late PhotoStore photos;

/// Writes a photo file straight into the account's folder.
Future<File> loosePhoto(String name) async {
  final Directory folder = await photos.folderFor(accountId);
  final File file = File('${folder.path}${Platform.pathSeparator}$name');
  file.writeAsStringSync('picture');
  return file;
}

/// Opens the account with whatever is in the store and waits for the
/// tidy-up to finish.
Future<FarmRepository> openWith(Map<String, Object> stored) async {
  SharedPreferences.setMockInitialValues(stored);
  final SharedPreferences prefs = await SharedPreferences.getInstance();
  final FarmRepository repository = FarmRepository(prefs, photos: photos);
  repository.openAccount(email: email, accountId: accountId);
  await repository.lastWrite;
  await repository.lastTidy;
  return repository;
}

void main() {
  setUp(() {
    root = Directory.systemTemp.createTempSync('harvestly-recovery');
    photos = PhotoStore(root: root);
  });

  tearDown(() {
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  test('broken saved data keeps every photo file', () async {
    final File photo = await loosePhoto('photo-1.jpg');

    await openWith(<String, Object>{FarmStorage.keyFor(email): 'not json'});

    expect(photo.existsSync(), isTrue);
  });

  test('data from a newer app keeps every photo file', () async {
    final File photo = await loosePhoto('photo-2.jpg');

    await openWith(<String, Object>{
      FarmStorage.keyFor(email): '{"schemaVersion": 99, "fields": []}',
    });

    expect(photo.existsSync(), isTrue);
  });

  test('a normal load removes a file no entry points at', () async {
    final File photo = await loosePhoto('photo-3.jpg');

    await openWith(<String, Object>{
      FarmStorage.keyFor(email): FarmStorage.encode(
        FarmSnapshot.sample(accountId),
      ),
    });

    expect(photo.existsSync(), isFalse);
  });
}
