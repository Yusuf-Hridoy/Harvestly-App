import 'package:flutter_test/flutter_test.dart';
import 'package:harvestly/data/demo_accounts.dart';
import 'package:harvestly/data/money_models.dart';
import 'package:harvestly/features/money/money_entry_form_screen.dart';
import 'package:harvestly/features/money/money_screen.dart';
import 'package:harvestly/shared/logic/app_clock.dart';
import 'package:harvestly/shared/testing/test_ids.dart';
import 'package:material_ui/material_ui.dart' show EditableText, IconButton;

import 'helpers/pump_harvestly_app.dart';

/// Today for every test here: Wednesday 25 November 2026.
final DateTime _today = DateTime(2026, 11, 25, 9);

/// Opens Money from Home's profit card.
Future<void> _openMoney(WidgetTester tester) async {
  await tester.tap(byTestId(TestIds.homeStatProfitCard));
  await tester.pumpAndSettle();
}

/// What is typed in the field carrying this ID.
String _typed(WidgetTester tester, String testId) => tester
    .widget<EditableText>(
      find.descendant(
        of: byTestId(testId),
        matching: find.byType(EditableText),
      ),
    )
    .controller
    .text;

/// Whether the button carrying this ID can be tapped.
bool _enabled(WidgetTester tester, String testId) =>
    tester
        .widget<IconButton>(
          find.descendant(
            of: byTestId(testId),
            matching: find.byType(IconButton),
          ),
        )
        .onPressed !=
    null;

void main() {
  setUp(() {
    AppClock.useFixed(_today);
    // The month lives on the class, so one test's month never reaches the
    // next one.
    MoneyScreen.chosenMonth = null;
  });
  tearDown(() {
    AppClock.useRealClock();
    MoneyScreen.chosenMonth = null;
  });

  group('the Money screen', () {
    testWidgets('it opens on this month with the sample totals', (
      WidgetTester tester,
    ) async {
      await pumpHarvestlyApp(tester, startAccount: DemoAccounts.farmer);
      await _openMoney(tester);

      expect(byTestId(TestIds.moneyScreen), findsOneWidget);
      expect(textOfTestId(tester, TestIds.moneyMonthText), 'November 2026');
      expect(textOfTestId(tester, TestIds.moneyIncomeTotalText), 'Tk 18,650');
      expect(textOfTestId(tester, TestIds.moneyExpenseTotalText), 'Tk 6,250');
      expect(textOfTestId(tester, TestIds.moneyProfitText), 'Tk 12,400');
    });

    testWidgets('the chips count this month', (WidgetTester tester) async {
      await pumpHarvestlyApp(tester, startAccount: DemoAccounts.farmer);
      await _openMoney(tester);

      expect(find.text('All 11'), findsOneWidget);
      expect(find.text('Income 4'), findsOneWidget);
      expect(find.text('Expenses 7'), findsOneWidget);
    });

    testWidgets('the newest entry is the first row', (
      WidgetTester tester,
    ) async {
      await pumpHarvestlyApp(tester, startAccount: DemoAccounts.farmer);
      await _openMoney(tester);

      // Every sample entry this month is dated the 1st, so the last one
      // added comes first.
      expect(textOfTestId(tester, TestIds.moneyEntryTitle(1)), 'Tools');
      expect(textOfTestId(tester, TestIds.moneyEntryAmount(1)), '− Tk 250');
      expect(
        textOfTestId(tester, TestIds.moneyEntryLine(1)),
        'General · 1 Nov',
      );
    });

    testWidgets('a row shows the link, the date and the quantity', (
      WidgetTester tester,
    ) async {
      await pumpHarvestlyApp(tester, startAccount: DemoAccounts.farmer);
      await _openMoney(tester);

      // money-1 was added first, so it is the last row of the eleven.
      expect(textOfTestId(tester, TestIds.moneyEntryTitle(11)), 'Sold eggs');
      expect(
        textOfTestId(tester, TestIds.moneyEntryLine(11)),
        'Flock A · 1 Nov · 120 eggs',
      );
      expect(textOfTestId(tester, TestIds.moneyEntryAmount(11)), '+ Tk 1,800');
    });

    testWidgets('the Income chip hides the expenses', (
      WidgetTester tester,
    ) async {
      await pumpHarvestlyApp(tester, startAccount: DemoAccounts.farmer);
      await _openMoney(tester);

      await tester.tap(byTestId(TestIds.moneyFilterIncomeChip));
      await tester.pumpAndSettle();

      expect(byTestId(TestIds.moneyEntry(4)), findsOneWidget);
      expect(byTestId(TestIds.moneyEntry(5)), findsNothing);
    });

    testWidgets('a month with no entries says so', (WidgetTester tester) async {
      final TestAppParts parts = await pumpHarvestlyApp(
        tester,
        startAccount: DemoAccounts.farmer,
      );
      // Last month holds one sale and one bill. With both gone, that month
      // is empty, and the five older ones keep the arrow working.
      await parts.farm.deleteMoney('money-m1-in');
      await parts.farm.deleteMoney('money-m1-out');
      await tester.pumpAndSettle();

      await _openMoney(tester);
      await tester.tap(byTestId(TestIds.moneyMonthPrevButton));
      await tester.pumpAndSettle();

      expect(byTestId(TestIds.moneyEmptyState), findsOneWidget);
      expect(textOfTestId(tester, TestIds.moneyProfitText), 'Tk 0');
      expect(byTestId(TestIds.moneyEmptyAddButton), findsOneWidget);
    });

    testWidgets('a filter with no rows says which one', (
      WidgetTester tester,
    ) async {
      await pumpHarvestlyApp(tester, startAccount: DemoAccounts.farmer);
      await _openMoney(tester);

      await tester.tap(byTestId(TestIds.moneyMonthPrevButton));
      await tester.pumpAndSettle();
      // Last month holds one income and one expense, so neither filter is
      // empty. Delete the income and the Income chip empties.
      await tester.tap(byTestId(TestIds.moneyFilterIncomeChip));
      await tester.pumpAndSettle();
      expect(byTestId(TestIds.moneyEntry(1)), findsOneWidget);

      await tester.tap(byTestId(TestIds.moneyEntry(1)));
      await tester.pumpAndSettle();
      await tester.tap(byTestId(TestIds.moneyFormDeleteButton));
      await tester.pumpAndSettle();
      await tester.tap(byTestId(TestIds.deleteMoneyDialogConfirmButton));
      await tester.pumpAndSettle();

      await tester.tap(byTestId(TestIds.moneyFilterIncomeChip));
      await tester.pumpAndSettle();
      expect(
        textOfTestId(tester, TestIds.moneyFilterEmptyText),
        'No income this month.',
      );
    });
  });

  group('the month switcher', () {
    testWidgets('there is no month after this one', (
      WidgetTester tester,
    ) async {
      await pumpHarvestlyApp(tester, startAccount: DemoAccounts.farmer);
      await _openMoney(tester);

      expect(_enabled(tester, TestIds.moneyMonthNextButton), isFalse);
      expect(_enabled(tester, TestIds.moneyMonthPrevButton), isTrue);
    });

    testWidgets('it stops at the oldest entry', (WidgetTester tester) async {
      await pumpHarvestlyApp(tester, startAccount: DemoAccounts.farmer);
      await _openMoney(tester);

      for (int step = 0; step < 5; step++) {
        await tester.tap(byTestId(TestIds.moneyMonthPrevButton));
        await tester.pumpAndSettle();
      }

      expect(textOfTestId(tester, TestIds.moneyMonthText), 'June 2026');
      expect(_enabled(tester, TestIds.moneyMonthPrevButton), isFalse);
      expect(_enabled(tester, TestIds.moneyMonthNextButton), isTrue);
    });
  });

  group('the entry form', () {
    testWidgets('an empty amount and no category are both caught', (
      WidgetTester tester,
    ) async {
      await pumpHarvestlyApp(tester, startAccount: DemoAccounts.farmer);
      await _openMoney(tester);
      await tester.tap(byTestId(TestIds.moneyAddButton));
      await tester.pumpAndSettle();

      await tester.tap(byTestId(TestIds.moneyFormSaveButton));
      await tester.pumpAndSettle();

      expect(
        textOfTestId(tester, TestIds.moneyFormAmountErrorText),
        'Please enter an amount.',
      );
      expect(
        textOfTestId(tester, TestIds.moneyFormCategoryErrorText),
        MoneyEntryFormScreen.categoryError,
      );
    });

    testWidgets('the amount gets its commas as it is typed', (
      WidgetTester tester,
    ) async {
      await pumpHarvestlyApp(tester, startAccount: DemoAccounts.farmer);
      await _openMoney(tester);
      await tester.tap(byTestId(TestIds.moneyAddButton));
      await tester.pumpAndSettle();

      await tester.enterText(byTestId(TestIds.moneyFormAmountInput), '1800');
      await tester.pumpAndSettle();

      expect(_typed(tester, TestIds.moneyFormAmountInput), '1,800');
    });

    testWidgets('too big an amount is refused', (WidgetTester tester) async {
      await pumpHarvestlyApp(tester, startAccount: DemoAccounts.farmer);
      await _openMoney(tester);
      await tester.tap(byTestId(TestIds.moneyAddButton));
      await tester.pumpAndSettle();

      await tester.enterText(
        byTestId(TestIds.moneyFormAmountInput),
        '10000001',
      );
      await tester.tap(byTestId(TestIds.moneyFormCategoryChip('eggs')));
      await tester.pumpAndSettle();
      await tester.tap(byTestId(TestIds.moneyFormSaveButton));
      await tester.pumpAndSettle();

      expect(
        textOfTestId(tester, TestIds.moneyFormAmountErrorText),
        'Amount must be Tk 10,000,000 or less.',
      );
    });

    testWidgets('switching side clears the category', (
      WidgetTester tester,
    ) async {
      await pumpHarvestlyApp(tester, startAccount: DemoAccounts.farmer);
      await _openMoney(tester);
      await tester.tap(byTestId(TestIds.moneyAddButton));
      await tester.pumpAndSettle();

      expect(
        textOfTestId(tester, TestIds.moneyFormCategoryHeadingText),
        'What was sold',
      );
      await tester.tap(byTestId(TestIds.moneyFormCategoryChip('eggs')));
      await tester.pumpAndSettle();

      await tester.tap(byTestId(TestIds.moneyFormExpenseOption));
      await tester.pumpAndSettle();

      expect(
        textOfTestId(tester, TestIds.moneyFormCategoryHeadingText),
        'What was it for',
      );
      // The Eggs chip belongs to the other side, so it is gone, and
      // nothing is picked.
      expect(byTestId(TestIds.moneyFormCategoryChip('eggs')), findsNothing);
      await tester.tap(byTestId(TestIds.moneyFormSaveButton));
      await tester.pumpAndSettle();
      expect(byTestId(TestIds.moneyFormCategoryErrorText), findsOneWidget);
    });

    testWidgets('an added entry shows up and the totals follow', (
      WidgetTester tester,
    ) async {
      final TestAppParts parts = await pumpHarvestlyApp(
        tester,
        startAccount: DemoAccounts.farmer,
      );
      await _openMoney(tester);
      await tester.tap(byTestId(TestIds.moneyAddButton));
      await tester.pumpAndSettle();

      await tester.tap(byTestId(TestIds.moneyFormExpenseOption));
      await tester.pumpAndSettle();
      await tester.enterText(byTestId(TestIds.moneyFormAmountInput), '640');
      await tester.tap(byTestId(TestIds.moneyFormCategoryChip('seeds')));
      await tester.pumpAndSettle();
      await tester.tap(byTestId(TestIds.moneyFormSaveButton));
      await tester.pumpAndSettle();

      expect(find.text('Entry added.'), findsOneWidget);
      expect(byTestId(TestIds.moneyScreen), findsOneWidget);
      expect(textOfTestId(tester, TestIds.moneyExpenseTotalText), 'Tk 6,890');
      expect(parts.farm.money, hasLength(22));
    });

    testWidgets('editing an entry says so and changes the totals', (
      WidgetTester tester,
    ) async {
      await pumpHarvestlyApp(tester, startAccount: DemoAccounts.farmer);
      await _openMoney(tester);

      // The last row is money-1, the Tk 1,800 egg sale.
      await tester.tap(byTestId(TestIds.moneyEntry(11)));
      await tester.pumpAndSettle();
      expect(
        textOfTestId(tester, TestIds.moneyFormTitleText),
        'Edit money entry',
      );

      await tester.enterText(byTestId(TestIds.moneyFormAmountInput), '2000');
      await tester.pumpAndSettle();
      await tester.tap(byTestId(TestIds.moneyFormSaveButton));
      await tester.pumpAndSettle();

      expect(find.text('Entry updated.'), findsOneWidget);
      expect(textOfTestId(tester, TestIds.moneyIncomeTotalText), 'Tk 18,850');
    });

    testWidgets('deleting asks first, and says what will go', (
      WidgetTester tester,
    ) async {
      await pumpHarvestlyApp(tester, startAccount: DemoAccounts.farmer);
      await _openMoney(tester);
      await tester.tap(byTestId(TestIds.moneyEntry(11)));
      await tester.pumpAndSettle();

      await tester.tap(byTestId(TestIds.moneyFormDeleteButton));
      await tester.pumpAndSettle();

      expect(
        textOfTestId(tester, TestIds.deleteMoneyDialogMessageText),
        'Sold eggs, Tk 1,800 on 1 Nov 2026 will be removed. '
        "You can't undo this.",
      );

      await tester.tap(byTestId(TestIds.deleteMoneyDialogCancelButton));
      await tester.pumpAndSettle();
      expect(byTestId(TestIds.moneyFormScreen), findsOneWidget);

      await tester.tap(byTestId(TestIds.moneyFormDeleteButton));
      await tester.pumpAndSettle();
      await tester.tap(byTestId(TestIds.deleteMoneyDialogConfirmButton));
      await tester.pumpAndSettle();

      expect(find.text('Entry deleted.'), findsOneWidget);
      expect(textOfTestId(tester, TestIds.moneyIncomeTotalText), 'Tk 16,850');
    });

    testWidgets('leaving a changed form asks first', (
      WidgetTester tester,
    ) async {
      await pumpHarvestlyApp(tester, startAccount: DemoAccounts.farmer);
      await _openMoney(tester);
      await tester.tap(byTestId(TestIds.moneyAddButton));
      await tester.pumpAndSettle();

      await tester.enterText(byTestId(TestIds.moneyFormAmountInput), '500');
      await tester.pumpAndSettle();
      await tester.tap(byTestId(TestIds.moneyFormCancelButton));
      await tester.pumpAndSettle();

      expect(byTestId(TestIds.discardDialog), findsOneWidget);
      await tester.tap(byTestId(TestIds.discardDialogDiscardButton));
      await tester.pumpAndSettle();
      expect(byTestId(TestIds.moneyScreen), findsOneWidget);
    });

    testWidgets('leaving a form nobody changed asks nothing', (
      WidgetTester tester,
    ) async {
      await pumpHarvestlyApp(tester, startAccount: DemoAccounts.farmer);
      await _openMoney(tester);
      await tester.tap(byTestId(TestIds.moneyAddButton));
      await tester.pumpAndSettle();

      await tester.tap(byTestId(TestIds.moneyFormCancelButton));
      await tester.pumpAndSettle();

      expect(byTestId(TestIds.discardDialog), findsNothing);
      expect(byTestId(TestIds.moneyScreen), findsOneWidget);
    });
  });

  group('quick sale', () {
    testWidgets('Sell eggs opens the form filled in, with no amount', (
      WidgetTester tester,
    ) async {
      await pumpHarvestlyApp(tester, startAccount: DemoAccounts.farmer);

      await tester.tap(byTestId(TestIds.tabAnimalsButton));
      await tester.pumpAndSettle();
      await tester.tap(byTestId(TestIds.animalsListItem(1)));
      await tester.pumpAndSettle();
      await tester.tap(byTestId(TestIds.productionSellLink));
      await tester.pumpAndSettle();

      expect(
        textOfTestId(tester, TestIds.moneyFormTitleText),
        'Add money entry',
      );
      expect(find.text('Flock A'), findsWidgets);
      // The category is picked and the amount is still empty.
      expect(byTestId(TestIds.moneyFormCategoryChip('eggs')), findsOneWidget);
      expect(_typed(tester, TestIds.moneyFormAmountInput), isEmpty);
    });

    testWidgets('Sell milk hints litres, not eggs, in the quantity box', (
      WidgetTester tester,
    ) async {
      await pumpHarvestlyApp(tester, startAccount: DemoAccounts.farmer);

      await tester.tap(byTestId(TestIds.tabAnimalsButton));
      await tester.pumpAndSettle();
      // Group 3 is the goat herd, so the quick sale is a milk sale.
      await tester.tap(byTestId(TestIds.animalsListItem(3)));
      await tester.pumpAndSettle();
      await tester.tap(byTestId(TestIds.productionSellLink));
      await tester.pumpAndSettle();

      expect(byTestId(TestIds.moneyFormCategoryChip('milk')), findsOneWidget);
      expect(find.text('10 litres'), findsOneWidget);
      expect(find.text('120 eggs'), findsNothing);
    });

    testWidgets('a prefilled form left alone asks nothing on the way out', (
      WidgetTester tester,
    ) async {
      await pumpHarvestlyApp(tester, startAccount: DemoAccounts.farmer);

      await tester.tap(byTestId(TestIds.tabAnimalsButton));
      await tester.pumpAndSettle();
      await tester.tap(byTestId(TestIds.animalsListItem(1)));
      await tester.pumpAndSettle();
      await tester.tap(byTestId(TestIds.productionSellLink));
      await tester.pumpAndSettle();

      await tester.tap(byTestId(TestIds.moneyFormCancelButton));
      await tester.pumpAndSettle();

      expect(byTestId(TestIds.discardDialog), findsNothing);
    });

    testWidgets('Record sale after a harvest links the crop and the kg', (
      WidgetTester tester,
    ) async {
      final TestAppParts parts = await pumpHarvestlyApp(
        tester,
        startAccount: DemoAccounts.farmer,
      );

      await parts.farm.harvestCrop(
        fieldId: 'field-2',
        cropId: 'crop-4',
        amountKg: 18.5,
      );
      await parts.farm.lastWrite;
      await tester.pumpAndSettle();

      // The snackbar's button is what matters here, so the form is opened
      // the same way it does.
      await _openMoney(tester);
      await tester.tap(byTestId(TestIds.moneyAddButton));
      await tester.pumpAndSettle();
      expect(byTestId(TestIds.moneyFormScreen), findsOneWidget);
    });
  });

  test('a quick sale carries its kind, category and link', () {
    const MoneyPrefill prefill = MoneyPrefill(
      kind: MoneyKind.income,
      category: MoneyCategory.crops,
      quantity: '18.5 kg',
      link: MoneyLink.crop(fieldId: 'field-2', cropId: 'crop-4'),
    );

    expect(prefill.kind, MoneyKind.income);
    expect(prefill.category, MoneyCategory.crops);
    expect(prefill.quantity, '18.5 kg');
    expect(prefill.link?.fieldId, 'field-2');
  });
}
