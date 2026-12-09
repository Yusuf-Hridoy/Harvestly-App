import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:harvestly/data/diary_models.dart';
import 'package:harvestly/data/farm_models.dart';
import 'package:harvestly/data/farm_repository.dart';
import 'package:harvestly/data/photo_store.dart';
import 'package:harvestly/shared/logic/app_clock.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Today for every test here: Wednesday 25 November 2026.
final DateTime _today = DateTime(2026, 11, 25, 9);

const DiaryOwner tomato = DiaryOwner.crop(fieldId: 'field-2', cropId: 'crop-4');
const DiaryOwner flockA = DiaryOwner.group('group-1');

late Directory root;
late PhotoStore photos;

Future<FarmRepository> farmer() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final SharedPreferences prefs = await SharedPreferences.getInstance();
  final FarmRepository repository = FarmRepository(prefs, photos: photos);
  repository.openAccount(email: 'farmer@harvestly.app', accountId: 'farmer');
  await repository.lastWrite;
  await repository.lastTidy;
  return repository;
}

/// A photo already copied into the account's folder.
Future<PhotoRef> savedPhoto(FarmRepository repository, String name) async {
  final File source = File('${root.path}${Platform.pathSeparator}$name');
  source.writeAsStringSync('picture');
  return (await repository.keepPhoto(source))!;
}

Future<bool> onDisk(PhotoRef photo) async =>
    (await photos.fileFor('farmer', photo)).existsSync();

void main() {
  setUp(() {
    AppClock.useFixed(_today);
    root = Directory.systemTemp.createTempSync('harvestly-diary');
    photos = PhotoStore(root: root);
  });

  tearDown(() {
    AppClock.useRealClock();
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  group('the farmer sample', () {
    test('Tomato has three entries, newest first', () async {
      final FarmRepository repository = await farmer();
      final List<DiaryEntry> entries = repository.diaryFor(tomato);

      expect(entries, hasLength(3));
      expect(entries[0].id, 'diary-1');
      expect(entries[1].id, 'diary-2');
      expect(entries[2].id, 'diary-3');
    });

    test('Flock A has one, and other owners have none', () async {
      final FarmRepository repository = await farmer();

      expect(repository.diaryCount(flockA), 1);
      expect(repository.diaryCount(const DiaryOwner.group('group-2')), 0);
      expect(
        repository.diaryCount(
          const DiaryOwner.crop(fieldId: 'field-1', cropId: 'crop-1'),
        ),
        0,
      );
    });

    test('the leaf check entry carries its result', () async {
      final FarmRepository repository = await farmer();
      final DiaryEntry entry = repository.diaryEntryById('diary-1')!;

      expect(entry.leafCheck?.result, 'spot');
      expect(entry.leafCheck?.confidence, 82);
      expect(entry.photos, hasLength(1));
      expect(entry.photos.single.isAsset, isTrue);
    });

    test('the sample uses no files at all', () async {
      final FarmRepository repository = await farmer();
      for (final DiaryEntry entry in repository.diary) {
        expect(entry.filePhotos, isEmpty);
      }
    });
  });

  group('adding and changing', () {
    test('a new entry goes in and comes back sorted by date', () async {
      final FarmRepository repository = await farmer();
      final DiaryEntry added = await repository.addDiaryEntry(
        owner: tomato,
        date: AppClock.today(),
        note: 'Today',
      );

      final List<DiaryEntry> entries = repository.diaryFor(tomato);
      expect(entries, hasLength(4));
      expect(entries.first.id, added.id);
    });

    test('two entries on the same day go newest written first', () async {
      final FarmRepository repository = await farmer();
      final DiaryEntry first = await repository.addDiaryEntry(
        owner: tomato,
        date: AppClock.today(),
        note: 'First',
      );
      AppClock.useFixed(_today.add(const Duration(minutes: 5)));
      final DiaryEntry second = await repository.addDiaryEntry(
        owner: tomato,
        date: AppClock.today(),
        note: 'Second',
      );

      final List<DiaryEntry> entries = repository.diaryFor(tomato);
      expect(entries[0].id, second.id);
      expect(entries[1].id, first.id);
    });

    test('editing changes the date, the note and the photos', () async {
      final FarmRepository repository = await farmer();
      await repository.editDiaryEntry(
        entryId: 'diary-3',
        date: DateTime(2026, 11, 1),
        note: 'Changed',
        photos: const <PhotoRef>[PhotoRef.sample('leaf_healthy.png')],
      );

      final DiaryEntry entry = repository.diaryEntryById('diary-3')!;
      expect(entry.note, 'Changed');
      expect(entry.date, DateTime(2026, 11, 1));
      expect(entry.photos, hasLength(1));
    });

    test('an entry that is gone is quietly ignored', () async {
      final FarmRepository repository = await farmer();
      await repository.editDiaryEntry(
        entryId: 'nope',
        date: AppClock.today(),
        note: 'x',
        photos: const <PhotoRef>[],
      );
      expect(repository.diary, hasLength(4));
    });
  });

  group('photo files', () {
    test('a photo taken off an entry is deleted once it is saved', () async {
      final FarmRepository repository = await farmer();
      final PhotoRef photo = await savedPhoto(repository, 'a.jpg');
      final DiaryEntry entry = await repository.addDiaryEntry(
        owner: tomato,
        date: AppClock.today(),
        note: 'With a photo',
        photos: <PhotoRef>[photo],
      );
      expect(await onDisk(photo), isTrue);

      await repository.editDiaryEntry(
        entryId: entry.id,
        date: entry.date,
        note: entry.note,
        photos: const <PhotoRef>[],
      );

      expect(await onDisk(photo), isFalse);
    });

    test('a photo that stays on the entry keeps its file', () async {
      final FarmRepository repository = await farmer();
      final PhotoRef kept = await savedPhoto(repository, 'keep.jpg');
      final PhotoRef dropped = await savedPhoto(repository, 'drop.jpg');
      final DiaryEntry entry = await repository.addDiaryEntry(
        owner: tomato,
        date: AppClock.today(),
        note: 'Two photos',
        photos: <PhotoRef>[kept, dropped],
      );

      await repository.editDiaryEntry(
        entryId: entry.id,
        date: entry.date,
        note: entry.note,
        photos: <PhotoRef>[kept],
      );

      expect(await onDisk(kept), isTrue);
      expect(await onDisk(dropped), isFalse);
    });

    test('deleting an entry deletes its photos', () async {
      final FarmRepository repository = await farmer();
      final PhotoRef photo = await savedPhoto(repository, 'b.jpg');
      final DiaryEntry entry = await repository.addDiaryEntry(
        owner: tomato,
        date: AppClock.today(),
        note: 'Going',
        photos: <PhotoRef>[photo],
      );

      await repository.deleteDiaryEntry(entry.id);

      expect(repository.diaryEntryById(entry.id), isNull);
      expect(await onDisk(photo), isFalse);
    });

    test(
      'a photo the user never saved can be thrown away on its own',
      () async {
        final FarmRepository repository = await farmer();
        final PhotoRef photo = await savedPhoto(repository, 'c.jpg');

        await repository.dropUnsavedPhoto(photo);

        expect(await onDisk(photo), isFalse);
      },
    );

    test(
      'taking the last photo off an empty entry removes the entry',
      () async {
        final FarmRepository repository = await farmer();
        final PhotoRef photo = await savedPhoto(repository, 'only.jpg');
        final DiaryEntry entry = await repository.addDiaryEntry(
          owner: tomato,
          date: AppClock.today(),
          note: '',
          photos: <PhotoRef>[photo],
        );

        await repository.removeDiaryPhotoAt(entryId: entry.id, at: 0);

        expect(repository.diaryEntryById(entry.id), isNull);
        expect(await onDisk(photo), isFalse);
      },
    );

    test(
      'taking the last photo off an entry with a note keeps the entry',
      () async {
        final FarmRepository repository = await farmer();
        final PhotoRef photo = await savedPhoto(repository, 'withnote.jpg');
        final DiaryEntry entry = await repository.addDiaryEntry(
          owner: tomato,
          date: AppClock.today(),
          note: 'Something written',
          photos: <PhotoRef>[photo],
        );

        await repository.removeDiaryPhotoAt(entryId: entry.id, at: 0);

        expect(repository.diaryEntryById(entry.id), isNotNull);
        expect(repository.diaryEntryById(entry.id)!.photos, isEmpty);
        expect(await onDisk(photo), isFalse);
      },
    );

    test('files nothing points at are cleared away at start-up', () async {
      final FarmRepository repository = await farmer();
      final PhotoRef orphan = await savedPhoto(repository, 'lost.jpg');
      expect(await onDisk(orphan), isTrue);

      // A fresh start with the same folder and the same saved data.
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final FarmRepository again = FarmRepository(prefs, photos: photos);
      again.openAccount(email: 'farmer@harvestly.app', accountId: 'farmer');
      await again.lastTidy;

      expect(await onDisk(orphan), isFalse);
    });

    test('Reset demo data empties the photo folder', () async {
      final FarmRepository repository = await farmer();
      final PhotoRef photo = await savedPhoto(repository, 'reset.jpg');
      await repository.addDiaryEntry(
        owner: tomato,
        date: AppClock.today(),
        note: 'Going at reset',
        photos: <PhotoRef>[photo],
      );

      await repository.resetToSample();
      await repository.lastTidy;

      expect(repository.diary, hasLength(4));
      expect((await photos.folderFor('farmer')).listSync(), isEmpty);
    });
  });

  group('when the thing a diary belongs to goes', () {
    test('deleting a crop takes its diary and photos', () async {
      final FarmRepository repository = await farmer();
      final PhotoRef photo = await savedPhoto(repository, 'crop.jpg');
      await repository.addDiaryEntry(
        owner: tomato,
        date: AppClock.today(),
        note: 'On the crop',
        photos: <PhotoRef>[photo],
      );

      await repository.deleteCrop(fieldId: 'field-2', cropId: 'crop-4');

      expect(repository.diaryFor(tomato), isEmpty);
      expect(await onDisk(photo), isFalse);
      // Another owner's diary is left alone.
      expect(repository.diaryCount(flockA), 1);
    });

    test('deleting a field takes every diary in it', () async {
      final FarmRepository repository = await farmer();
      await repository.deleteField('field-2');

      expect(repository.diaryFor(tomato), isEmpty);
      expect(repository.diaryCount(flockA), 1);
    });

    test('deleting an animal group takes its diary', () async {
      final FarmRepository repository = await farmer();
      await repository.deleteGroup('group-1');

      expect(repository.diaryCount(flockA), 0);
      expect(repository.diaryFor(tomato), hasLength(3));
    });
  });

  group('harvesting', () {
    test('it keeps the diary and remembers which crop it was', () async {
      final FarmRepository repository = await farmer();
      await repository.harvestCrop(
        fieldId: 'field-2',
        cropId: 'crop-4',
        amountKg: 12,
      );

      // The crop is gone from the field.
      expect(repository.cropById('field-2', 'crop-4'), isNull);
      // Its diary is still there, under the same owner.
      expect(repository.diaryFor(tomato), hasLength(3));

      final Field field = repository.fieldById('field-2')!;
      final Harvest harvest = field.harvests.first;
      expect(harvest.cropId, 'crop-4');
    });
  });
}
