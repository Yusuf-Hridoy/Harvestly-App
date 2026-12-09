import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:harvestly/data/diary_models.dart';
import 'package:harvestly/data/farm_repository.dart';
import 'package:harvestly/data/farm_storage.dart';
import 'package:harvestly/data/photo_store.dart';
import 'package:harvestly/shared/logic/app_clock.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Today for every test here: Wednesday 25 November 2026.
final DateTime _today = DateTime(2026, 11, 25, 9);

const String _email = 'farmer@harvestly.app';

late Directory _root;

/// Phase 4 data: fields, animals and tasks, but no diary.
String _version3() => jsonEncode(<String, dynamic>{
  'schemaVersion': 3,
  'fields': <Map<String, dynamic>>[
    <String, dynamic>{
      'id': 'field-9',
      'name': 'Upgrade check 5',
      'sizeAcres': 0.4,
      'soil': 'loam',
      'note': '',
      'corners': <Map<String, dynamic>>[
        <String, dynamic>{'x': 0.2, 'y': 0.2},
        <String, dynamic>{'x': 0.8, 'y': 0.2},
        <String, dynamic>{'x': 0.8, 'y': 0.8},
        <String, dynamic>{'x': 0.2, 'y': 0.8},
      ],
      'crops': <Map<String, dynamic>>[],
      'harvests': <Map<String, dynamic>>[],
    },
  ],
  'animals': <Map<String, dynamic>>[
    <String, dynamic>{
      'id': 'group-9',
      'name': 'Upgrade flock',
      'type': 'hens',
      'count': 5,
      'startedOn': '2026-11-01T00:00:00.000',
    },
  ],
  'tasks': <Map<String, dynamic>>[
    <String, dynamic>{
      'id': 'task-9',
      'title': 'Upgrade task 5',
      'note': '',
      'dueAt': '2026-11-26T09:00:00.000',
      'repeat': 'none',
      'reminder': 'atDue',
    },
  ],
});

Future<FarmRepository> _open(String? stored) async {
  SharedPreferences.setMockInitialValues(<String, Object>{
    FarmStorage.keyFor(_email): ?stored,
  });
  final SharedPreferences prefs = await SharedPreferences.getInstance();
  final FarmRepository repository = FarmRepository(
    prefs,
    photos: PhotoStore(root: _root),
  );
  repository.openAccount(email: _email, accountId: 'farmer');
  await repository.lastWrite;
  await repository.lastTidy;
  return repository;
}

Future<Map<String, dynamic>> _saved() async {
  final SharedPreferences prefs = await SharedPreferences.getInstance();
  return jsonDecode(prefs.getString(FarmStorage.keyFor(_email))!)
      as Map<String, dynamic>;
}

void main() {
  setUp(() {
    AppClock.useFixed(_today);
    _root = Directory.systemTemp.createTempSync('harvestly-v4');
  });

  tearDown(() {
    AppClock.useRealClock();
    if (_root.existsSync()) _root.deleteSync(recursive: true);
  });

  test('the app writes version 4', () {
    expect(FarmStorage.schemaVersion, 4);
  });

  test('version 3 data keeps everything and gains the sample diary', () async {
    final FarmRepository repository = await _open(_version3());

    // Nothing the user had is touched.
    expect(repository.fields, hasLength(1));
    expect(repository.fields.single.name, 'Upgrade check 5');
    expect(repository.animals, hasLength(1));
    expect(repository.animals.single.name, 'Upgrade flock');
    expect(repository.tasks, hasLength(1));
    expect(repository.tasks.single.title, 'Upgrade task 5');
    expect(repository.tasks.single.reminder.isOn, isTrue);

    // Phase 4 could not have a diary, so the sample entries are added.
    expect(repository.diary, hasLength(4));
    expect(repository.diary.first.id, 'diary-1');
  });

  test('the upgrade is written back as version 4 at once', () async {
    await _open(_version3());

    final Map<String, dynamic> saved = await _saved();
    expect(saved['schemaVersion'], 4);
    expect(saved['fields'] as List<dynamic>, hasLength(1));
    expect(saved['animals'] as List<dynamic>, hasLength(1));
    expect(saved['tasks'] as List<dynamic>, hasLength(1));
    expect(saved['diary'] as List<dynamic>, hasLength(4));
  });

  test('version 1 data gains animals, tasks and a diary in one step', () async {
    final FarmRepository repository = await _open('{"fields":[]}');

    expect(repository.fields, isEmpty);
    expect(repository.animals, hasLength(4));
    expect(repository.tasks, hasLength(10));
    expect(repository.diary, hasLength(4));
    expect((await _saved())['schemaVersion'], 4);
  });

  test('version 4 data is loaded exactly as it was', () async {
    final FarmRepository first = await _open(null);
    await first.addDiaryEntry(
      owner: const DiaryOwner.group('group-1'),
      date: DateTime(2026, 11, 24),
      note: 'Only entry',
    );
    await first.lastWrite;

    final String saved = (await SharedPreferences.getInstance()).getString(
      FarmStorage.keyFor(_email),
    )!;
    final FarmRepository second = await _open(saved);

    expect(second.diary, hasLength(5));
    expect(second.diary.last.note, 'Only entry');
    // Nothing was added a second time.
    expect(
      second.diary.where((DiaryEntry e) => e.id == 'diary-1'),
      hasLength(1),
    );
  });

  test('an entry survives a save and a load with everything on it', () async {
    final FarmRepository first = await _open(null);
    await first.addDiaryEntry(
      owner: const DiaryOwner.crop(fieldId: 'field-2', cropId: 'crop-4'),
      date: DateTime(2026, 11, 20),
      note: 'Spots again',
      photos: const <PhotoRef>[
        PhotoRef.sample('leaf_spot.png'),
        PhotoRef.file('photo-1.jpg'),
      ],
      leafCheck: const LeafCheckRecord(result: 'spot', confidence: 82),
    );
    await first.lastWrite;

    final String saved = (await SharedPreferences.getInstance()).getString(
      FarmStorage.keyFor(_email),
    )!;
    final DiaryEntry back = (await _open(saved)).diary.last;

    expect(back.note, 'Spots again');
    expect(back.date, DateTime(2026, 11, 20));
    expect(back.owner.isCrop, isTrue);
    expect(back.owner.fieldId, 'field-2');
    expect(back.owner.id, 'crop-4');
    expect(back.photos, hasLength(2));
    expect(back.photos.first.isAsset, isTrue);
    expect(back.photos.last.isFile, isTrue);
    expect(back.leafCheck?.result, 'spot');
    expect(back.leafCheck?.confidence, 82);
  });

  test('broken data is backed up and the sample is loaded', () async {
    const String broken = 'not json at all';
    final FarmRepository repository = await _open(broken);

    expect(repository.fields, hasLength(4));
    expect(repository.diary, hasLength(4));

    final SharedPreferences prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(FarmStorage.backupKeyFor(_email)), broken);
    expect((await _saved())['schemaVersion'], 4);
  });

  test('a newer version is backed up and the sample is loaded', () async {
    const String fromTheFuture =
        '{"schemaVersion":5,"fields":[],"animals":[],"tasks":[],"diary":[]}';
    final FarmRepository repository = await _open(fromTheFuture);

    expect(repository.diary, hasLength(4));
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(FarmStorage.backupKeyFor(_email)), fromTheFuture);
  });

  test('an account with no sample starts with no diary', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final FarmRepository repository = FarmRepository(
      prefs,
      photos: PhotoStore(root: _root),
    );
    repository.openAccount(email: 'new@harvestly.app', accountId: 'new');
    await repository.lastWrite;

    expect(repository.diary, isEmpty);
  });
}
