import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:harvestly/data/farm_repository.dart';
import 'package:harvestly/data/farm_storage.dart';
import 'package:harvestly/data/money_models.dart';
import 'package:harvestly/data/photo_store.dart';
import 'package:harvestly/shared/logic/app_clock.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Today for every test here: Wednesday 25 November 2026.
final DateTime _today = DateTime(2026, 11, 25, 9);

const String _email = 'farmer@harvestly.app';

late Directory _root;

/// Phase 5 data: fields, animals, tasks and a diary, but no money.
String _version4() => jsonEncode(<String, dynamic>{
  'schemaVersion': 4,
  'fields': <Map<String, dynamic>>[
    <String, dynamic>{
      'id': 'field-9',
      'name': 'Upgrade check 6',
      'sizeAcres': 0.4,
      'soil': 'loam',
      'note': '',
      'corners': <Map<String, dynamic>>[],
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
      'title': 'Upgrade task 6',
      'note': '',
      'dueAt': '2026-11-26T09:00:00.000',
      'repeat': 'none',
      'reminder': 'atDue',
    },
  ],
  'diary': <Map<String, dynamic>>[
    <String, dynamic>{
      'id': 'diary-9',
      'owner': <String, dynamic>{'kind': 'group', 'id': 'group-9'},
      'date': '2026-11-20T00:00:00.000',
      'note': 'Upgrade note',
      'photos': <String>['file:photo-9.jpg'],
      'createdAt': '2026-11-20T09:00:00.000',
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
    _root = Directory.systemTemp.createTempSync('harvestly-v5');
  });

  tearDown(() {
    AppClock.useRealClock();
    if (_root.existsSync()) _root.deleteSync(recursive: true);
  });

  test('the app writes version 5', () {
    expect(FarmStorage.schemaVersion, 5);
  });

  test('version 4 data keeps everything and gains the sample money', () async {
    final FarmRepository repository = await _open(_version4());

    // Nothing the user had is touched, the diary photo included.
    expect(repository.fields, hasLength(1));
    expect(repository.fields.single.name, 'Upgrade check 6');
    expect(repository.animals.single.name, 'Upgrade flock');
    expect(repository.tasks.single.title, 'Upgrade task 6');
    expect(repository.diary, hasLength(1));
    expect(repository.diary.single.note, 'Upgrade note');
    expect(repository.diary.single.photos.single.fileName, 'photo-9.jpg');

    // Phase 5 could not have money, so the sample entries are added.
    expect(repository.money, hasLength(21));
    expect(repository.money.first.id, 'money-1');
    expect(repository.profitThisMonth, 12400);
  });

  test('the upgrade is written back as version 5 at once', () async {
    await _open(_version4());

    final Map<String, dynamic> saved = await _saved();
    expect(saved['schemaVersion'], 5);
    expect(saved['fields'] as List<dynamic>, hasLength(1));
    expect(saved['diary'] as List<dynamic>, hasLength(1));
    expect(saved['money'] as List<dynamic>, hasLength(21));
  });

  test('version 5 data is loaded exactly as it was', () async {
    final FarmRepository first = await _open(null);
    await first.addMoney(
      kind: MoneyKind.expense,
      category: MoneyCategory.tools,
      amount: 320,
      date: _today,
      quantity: '1 spade',
      link: null,
      note: 'Only entry',
    );
    await first.lastWrite;

    final String saved = (await SharedPreferences.getInstance()).getString(
      FarmStorage.keyFor(_email),
    )!;
    final FarmRepository second = await _open(saved);

    expect(second.money, hasLength(22));
    final MoneyEntry last = second.money.last;
    expect(last.amount, 320);
    expect(last.quantity, '1 spade');
    expect(last.note, 'Only entry');
    expect(last.category, MoneyCategory.tools);
    // Nothing was added a second time.
    expect(
      second.money.where((MoneyEntry entry) => entry.id == 'money-1'),
      hasLength(1),
    );
  });

  test('a money entry survives a save with everything on it', () async {
    final FarmRepository first = await _open(null);
    await first.addMoney(
      kind: MoneyKind.income,
      category: MoneyCategory.crops,
      amount: 1110,
      date: DateTime(2026, 11, 24),
      quantity: '18.5 kg',
      link: const MoneyLink.crop(fieldId: 'field-2', cropId: 'crop-4'),
      note: 'Sold at the market',
    );
    await first.lastWrite;

    final String saved = (await SharedPreferences.getInstance()).getString(
      FarmStorage.keyFor(_email),
    )!;
    final MoneyEntry back = (await _open(saved)).money.last;

    expect(back.link?.kind, MoneyLinkKind.crop);
    expect(back.link?.id, 'crop-4');
    expect(back.link?.fieldId, 'field-2');
    expect(back.date, DateTime(2026, 11, 24));
    expect(back.note, 'Sold at the market');
  });

  test('broken data is backed up and the sample money is loaded', () async {
    const String broken = 'not json at all';
    final FarmRepository repository = await _open(broken);

    expect(repository.money, hasLength(21));
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(FarmStorage.backupKeyFor(_email)), broken);
    expect((await _saved())['schemaVersion'], 5);
  });

  test('a newer version is backed up and the sample is loaded', () async {
    const String fromTheFuture =
        '{"schemaVersion":6,"fields":[],"animals":[],"tasks":[],"diary":[],'
        '"money":[]}';
    final FarmRepository repository = await _open(fromTheFuture);

    expect(repository.fields, hasLength(4));
    expect(repository.money, hasLength(21));

    final SharedPreferences prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(FarmStorage.backupKeyFor(_email)), fromTheFuture);
  });
}
