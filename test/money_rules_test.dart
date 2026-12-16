import 'package:flutter_test/flutter_test.dart';
import 'package:harvestly/app/app_colors.dart';
import 'package:harvestly/data/money_models.dart';
import 'package:harvestly/data/money_rules.dart';
import 'package:harvestly/features/money/widgets/money_totals_card.dart';
import 'package:harvestly/shared/logic/app_clock.dart';

/// Today for every test here: Wednesday 25 November 2026.
final DateTime _today = DateTime(2026, 11, 25, 9);

MoneyEntry _entry({
  required MoneyKind kind,
  required int amount,
  required DateTime date,
  MoneyCategory? category,
  String id = 'money-x',
}) => MoneyEntry(
  id: id,
  kind: kind,
  category:
      category ??
      (kind == MoneyKind.income ? MoneyCategory.eggs : MoneyCategory.feed),
  amount: amount,
  date: date,
  createdAt: date,
);

void main() {
  setUp(() => AppClock.useFixed(_today));
  tearDown(AppClock.useRealClock);

  group('money text', () {
    test('an amount is written with Tk and commas', () {
      expect(MoneyRules.money(0), 'Tk 0');
      expect(MoneyRules.money(999), 'Tk 999');
      expect(MoneyRules.money(1000), 'Tk 1,000');
      expect(MoneyRules.money(1250000), 'Tk 1,250,000');
      expect(MoneyRules.money(10000000), 'Tk 10,000,000');
    });

    test('income is signed with a plus and an expense with a real minus', () {
      final MoneyEntry income = _entry(
        kind: MoneyKind.income,
        amount: 1800,
        date: _today,
      );
      final MoneyEntry expense = _entry(
        kind: MoneyKind.expense,
        amount: 2400,
        date: _today,
      );

      expect(MoneyRules.signedAmount(income), '+ Tk 1,800');
      expect(MoneyRules.signedAmount(expense), '− Tk 2,400');
    });

    test('a profit below zero carries the minus, and zero does not', () {
      expect(MoneyRules.profit(12400), 'Tk 12,400');
      expect(MoneyRules.profit(0), 'Tk 0');
      expect(MoneyRules.profit(-1200), '− Tk 1,200');
    });
  });

  group('the profit color', () {
    test('above zero is the income color, in both themes', () {
      expect(
        MoneyTotalsCard.profitColor(1, AppColors.light),
        AppColors.light.income,
      );
      expect(
        MoneyTotalsCard.profitColor(1, AppColors.dark),
        AppColors.dark.income,
      );
    });

    test('exactly zero is the plain text color', () {
      expect(
        MoneyTotalsCard.profitColor(0, AppColors.light),
        AppColors.light.text,
      );
    });

    test('below zero is the error color', () {
      expect(
        MoneyTotalsCard.profitColor(-1, AppColors.light),
        AppColors.light.error,
      );
    });
  });

  group('month totals', () {
    final List<MoneyEntry> entries = <MoneyEntry>[
      // The last day of October and the first of November, which is where a
      // month total can go wrong.
      _entry(
        kind: MoneyKind.income,
        amount: 500,
        date: DateTime(2026, 10, 31),
        id: 'money-1',
      ),
      _entry(
        kind: MoneyKind.income,
        amount: 1800,
        date: DateTime(2026, 11, 1),
        id: 'money-2',
      ),
      _entry(
        kind: MoneyKind.expense,
        amount: 600,
        date: DateTime(2026, 11, 30),
        id: 'money-3',
      ),
      _entry(
        kind: MoneyKind.expense,
        amount: 100,
        date: DateTime(2026, 12, 1),
        id: 'money-4',
      ),
    ];

    test('the 31st belongs to its own month, not the next one', () {
      final DateTime october = DateTime(2026, 10);
      expect(MoneyRules.incomeIn(entries, october), 500);
      expect(MoneyRules.expensesIn(entries, october), 0);
    });

    test('November holds only November', () {
      final DateTime november = DateTime(2026, 11);
      expect(MoneyRules.incomeIn(entries, november), 1800);
      expect(MoneyRules.expensesIn(entries, november), 600);
      expect(MoneyRules.profitIn(entries, november), 1200);
    });

    test('a month with more going out than coming in is below zero', () {
      expect(MoneyRules.profitIn(entries, DateTime(2026, 12)), -100);
    });

    test('a month with nothing in it is all zero', () {
      expect(MoneyRules.profitIn(entries, DateTime(2026, 9)), 0);
    });
  });

  group('sorting and spending', () {
    test('newest date first, newest added first on the same day', () {
      final MoneyEntry older = MoneyEntry(
        id: 'money-1',
        kind: MoneyKind.income,
        category: MoneyCategory.eggs,
        amount: 100,
        date: DateTime(2026, 11, 20),
        createdAt: DateTime(2026, 11, 20, 8),
      );
      final MoneyEntry sameDayFirst = MoneyEntry(
        id: 'money-2',
        kind: MoneyKind.income,
        category: MoneyCategory.eggs,
        amount: 200,
        date: DateTime(2026, 11, 24),
        createdAt: DateTime(2026, 11, 24, 8),
      );
      final MoneyEntry sameDayLater = MoneyEntry(
        id: 'money-3',
        kind: MoneyKind.income,
        category: MoneyCategory.eggs,
        amount: 300,
        date: DateTime(2026, 11, 24),
        createdAt: DateTime(2026, 11, 24, 17),
      );

      final List<MoneyEntry> sorted = MoneyRules.sorted(<MoneyEntry>[
        older,
        sameDayFirst,
        sameDayLater,
      ]);

      expect(sorted.map((MoneyEntry entry) => entry.id).toList(), <String>[
        'money-3',
        'money-2',
        'money-1',
      ]);
    });

    test('spending by type is largest first and leaves income out', () {
      final List<MoneyEntry> entries = <MoneyEntry>[
        _entry(
          kind: MoneyKind.expense,
          amount: 900,
          date: _today,
          category: MoneyCategory.labour,
        ),
        _entry(
          kind: MoneyKind.expense,
          amount: 2400,
          date: _today,
          category: MoneyCategory.feed,
        ),
        _entry(
          kind: MoneyKind.expense,
          amount: 750,
          date: _today,
          category: MoneyCategory.feed,
        ),
        _entry(kind: MoneyKind.income, amount: 9999, date: _today),
      ];

      final List<({MoneyCategory category, int amount})> rows =
          MoneyRules.spendingByCategory(entries, DateTime(2026, 11));

      expect(rows, hasLength(2));
      expect(rows.first.category, MoneyCategory.feed);
      expect(rows.first.amount, 3150);
      expect(rows.last.category, MoneyCategory.labour);
      expect(rows.last.amount, 900);
    });
  });

  group('the amount a user typed', () {
    test('an empty amount is refused', () {
      expect(MoneyRules.amountError(''), 'Please enter an amount.');
    });

    test('paisa are refused', () {
      expect(
        MoneyRules.amountError('18.50'),
        'Use whole Taka only, like 1800.',
      );
    });

    test('zero is too small and ten million and one is too big', () {
      expect(MoneyRules.amountError('0'), 'Amount must be at least Tk 1.');
      expect(
        MoneyRules.amountError('10000001'),
        'Amount must be Tk 10,000,000 or less.',
      );
    });

    test('the two ends are both fine', () {
      expect(MoneyRules.amountError('1'), isNull);
      expect(MoneyRules.amountError('10000000'), isNull);
    });
  });

  group('the quantity hint', () {
    test('every category hints its own unit', () {
      expect(MoneyCategory.eggs.quantityHint, '120 eggs');
      expect(MoneyCategory.milk.quantityHint, '10 litres');
      expect(MoneyCategory.crops.quantityHint, '25 kg');
      expect(MoneyCategory.animals.quantityHint, '2 goats');
      expect(MoneyCategory.feed.quantityHint, '3 bags');
      expect(MoneyCategory.seeds.quantityHint, '1 kg');
      expect(MoneyCategory.medicine.quantityHint, '2 bottles');
      expect(MoneyCategory.tools.quantityHint, '1 piece');
      expect(MoneyCategory.labour.quantityHint, '3 days');
    });

    test('"Other" has no hint, and nothing else falls back to eggs', () {
      expect(MoneyCategory.otherIncome.quantityHint, isNull);
      expect(MoneyCategory.otherExpense.quantityHint, isNull);
      for (final MoneyCategory category in MoneyCategory.values) {
        if (category == MoneyCategory.eggs) continue;
        expect(category.quantityHint, isNot('120 eggs'));
      }
    });
  });
}
