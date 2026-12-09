import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:harvestly/data/farm_models.dart';
import 'package:harvestly/data/farm_repository.dart';
import 'package:harvestly/data/money_models.dart';
import 'package:harvestly/data/money_rules.dart';
import 'package:harvestly/data/photo_store.dart';
import 'package:harvestly/shared/logic/app_clock.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Today for every test here: Wednesday 25 November 2026.
final DateTime _today = DateTime(2026, 11, 25, 9);

late Directory _root;

Future<FarmRepository> _farmer() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final SharedPreferences prefs = await SharedPreferences.getInstance();
  final FarmRepository repository = FarmRepository(
    prefs,
    photos: PhotoStore(root: _root),
  );
  repository.openAccount(email: 'farmer@harvestly.app', accountId: 'farmer');
  await repository.lastWrite;
  await repository.lastTidy;
  return repository;
}

void main() {
  setUp(() {
    AppClock.useFixed(_today);
    _root = Directory.systemTemp.createTempSync('harvestly-money');
  });

  tearDown(() {
    AppClock.useRealClock();
    if (_root.existsSync()) _root.deleteSync(recursive: true);
  });

  group('the farmer sample', () {
    test('this month adds up to the numbers the brief gives', () async {
      final FarmRepository repository = await _farmer();
      final DateTime month = MoneyRules.monthStart(_today);

      expect(MoneyRules.incomeIn(repository.money, month), 18650);
      expect(MoneyRules.expensesIn(repository.money, month), 6250);
      expect(repository.profitThisMonth, 12400);
      expect(MoneyRules.inMonth(repository.money, month), hasLength(11));
    });

    test('the five months before this one each have two entries', () async {
      final FarmRepository repository = await _farmer();

      for (int back = 1; back <= 5; back++) {
        final DateTime month = MoneyRules.monthBack(
          MoneyRules.monthStart(_today),
          back,
        );
        expect(MoneyRules.inMonth(repository.money, month), hasLength(2));
      }
      final DateTime lastMonth = MoneyRules.monthBack(
        MoneyRules.monthStart(_today),
        1,
      );
      expect(MoneyRules.incomeIn(repository.money, lastMonth), 15900);
      expect(MoneyRules.expensesIn(repository.money, lastMonth), 6600);
    });

    test('spending by type matches the brief', () async {
      final FarmRepository repository = await _farmer();
      final List<({MoneyCategory category, int amount})> rows =
          MoneyRules.spendingByCategory(
            repository.money,
            MoneyRules.monthStart(_today),
          );

      expect(
        rows
            .map(
              (({MoneyCategory category, int amount}) row) =>
                  '${row.category.label} ${row.amount}',
            )
            .toList(),
        <String>[
          'Feed 3150',
          'Medicine 1450',
          'Labour 900',
          'Seeds 500',
          'Tools 250',
        ],
      );
    });

    test('a linked entry reads the name of what it points at', () async {
      final FarmRepository repository = await _farmer();
      final MoneyEntry eggs = repository.moneyById('money-1')!;
      final MoneyEntry crops = repository.moneyById('money-3')!;
      final MoneyEntry labour = repository.moneyById('money-9')!;

      expect(repository.moneyLinkNameFor(eggs), 'Flock A');
      expect(repository.moneyLinkNameFor(crops), 'Tomato');
      expect(repository.moneyLinkNameFor(labour), 'General');
    });
  });

  group('adding, editing and deleting', () {
    test('an entry is added with everything on it', () async {
      final FarmRepository repository = await _farmer();

      final MoneyEntry added = await repository.addMoney(
        kind: MoneyKind.expense,
        category: MoneyCategory.seeds,
        amount: 640,
        date: DateTime(2026, 11, 24, 15),
        quantity: '2 packs',
        link: const MoneyLink.field('field-1'),
        note: 'Radish seeds',
      );

      expect(repository.money.last.id, added.id);
      expect(added.amount, 640);
      // The time of day is cut off: an entry is dated by day.
      expect(added.date, DateTime(2026, 11, 24));
      expect(repository.profitThisMonth, 12400 - 640);
    });

    test('an edit changes the entry and the totals follow', () async {
      final FarmRepository repository = await _farmer();

      await repository.editMoney(
        entryId: 'money-1',
        kind: MoneyKind.income,
        category: MoneyCategory.eggs,
        amount: 2000,
        date: _today,
        quantity: '130 eggs',
        link: const MoneyLink.group('group-1'),
        note: '',
      );

      expect(repository.moneyById('money-1')!.amount, 2000);
      expect(repository.profitThisMonth, 12600);
    });

    test('an edit can clear the link', () async {
      final FarmRepository repository = await _farmer();

      await repository.editMoney(
        entryId: 'money-1',
        kind: MoneyKind.income,
        category: MoneyCategory.eggs,
        amount: 1800,
        date: _today,
        quantity: '',
        link: null,
        note: '',
      );

      expect(repository.moneyById('money-1')!.link, isNull);
      expect(
        repository.moneyLinkNameFor(repository.moneyById('money-1')!),
        'General',
      );
    });

    test('deleting takes the entry out of the totals', () async {
      final FarmRepository repository = await _farmer();

      await repository.deleteMoney('money-1');

      expect(repository.moneyById('money-1'), isNull);
      expect(repository.profitThisMonth, 12400 - 1800);
    });
  });

  group('when the thing an entry points at is deleted', () {
    test('deleting a group keeps the entry and clears its link', () async {
      final FarmRepository repository = await _farmer();

      await repository.deleteGroup('group-1');

      final MoneyEntry eggs = repository.moneyById('money-1')!;
      expect(eggs.link, isNull);
      expect(repository.moneyLinkNameFor(eggs), 'General');
      // The money itself is still counted.
      expect(repository.profitThisMonth, 12400);
    });

    test('deleting a crop clears only that crop\'s link', () async {
      final FarmRepository repository = await _farmer();

      await repository.deleteCrop(fieldId: 'field-2', cropId: 'crop-4');

      expect(repository.moneyById('money-3')!.link, isNull);
      expect(repository.moneyById('money-1')!.link, isNotNull);
    });

    test('deleting a field clears the field and its crops', () async {
      final FarmRepository repository = await _farmer();
      final Field field = repository.fieldById('field-2')!;
      expect(field.crops, isNotEmpty);

      await repository.deleteField('field-2');

      // money-3 pointed at a crop inside field-2.
      expect(repository.moneyById('money-3')!.link, isNull);
    });

    test('a harvested crop still reads its own name', () async {
      final FarmRepository repository = await _farmer();

      await repository.harvestCrop(
        fieldId: 'field-2',
        cropId: 'crop-4',
        amountKg: 18.5,
      );

      // The crop has moved to the past harvests, and the sale made right
      // after it still says which crop it was.
      expect(
        repository.moneyLinkNameFor(repository.moneyById('money-3')!),
        'Tomato',
      );
    });
  });

  test('reset demo data puts the sample money back', () async {
    final FarmRepository repository = await _farmer();
    await repository.deleteMoney('money-1');
    await repository.deleteMoney('money-2');
    expect(repository.money, hasLength(19));

    await repository.resetToSample();
    await repository.lastTidy;

    expect(repository.money, hasLength(21));
    expect(repository.profitThisMonth, 12400);
  });

  test('a new account has no money at all', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final FarmRepository repository = FarmRepository(
      prefs,
      photos: PhotoStore(root: _root),
    );
    repository.openAccount(email: 'new@harvestly.app', accountId: 'new');
    await repository.lastWrite;
    await repository.lastTidy;

    expect(repository.money, isEmpty);
    expect(repository.profitThisMonth, 0);
  });
}
