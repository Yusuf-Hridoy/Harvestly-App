import 'package:flutter_test/flutter_test.dart';
import 'package:harvestly/data/demo_accounts.dart';
import 'package:harvestly/features/money/money_screen.dart';
import 'package:harvestly/shared/logic/app_clock.dart';
import 'package:harvestly/shared/testing/test_ids.dart';

import 'package:harvestly/shared/testing/test_id_wrapper.dart';
import 'package:material_ui/material_ui.dart' show Widget;

import 'helpers/pump_harvestly_app.dart';

/// Today for every test here: Wednesday 25 November 2026.
final DateTime _today = DateTime(2026, 11, 25, 9);

/// Presses Android's back button, the way the system does.
Future<void> _androidBack(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await tester.pumpAndSettle();
}

/// Opens the More tab.
Future<void> _openMore(WidgetTester tester) async {
  await tester.tap(byTestId(TestIds.tabMoreButton));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    AppClock.useFixed(_today);
    MoneyScreen.chosenMonth = null;
  });
  tearDown(() {
    AppClock.useRealClock();
    MoneyScreen.chosenMonth = null;
  });

  group('leaving Money', () {
    testWidgets('Home → Money → the back arrow lands on Home', (
      WidgetTester tester,
    ) async {
      await pumpHarvestlyApp(tester, startAccount: DemoAccounts.farmer);

      await tester.tap(byTestId(TestIds.homeStatProfitCard));
      await tester.pumpAndSettle();
      expect(byTestId(TestIds.moneyScreen), findsOneWidget);

      await tester.tap(byTestId(TestIds.moneyBackButton));
      await tester.pumpAndSettle();

      expect(byTestId(TestIds.homeScreen), findsOneWidget);
      expect(byTestId(TestIds.moneyScreen), findsNothing);
    });

    testWidgets('Home → Money → Android back lands on Home', (
      WidgetTester tester,
    ) async {
      await pumpHarvestlyApp(tester, startAccount: DemoAccounts.farmer);

      await tester.tap(byTestId(TestIds.homeStatProfitCard));
      await tester.pumpAndSettle();

      await _androidBack(tester);

      expect(byTestId(TestIds.homeScreen), findsOneWidget);
    });

    testWidgets('More → Money → back lands on More', (
      WidgetTester tester,
    ) async {
      await pumpHarvestlyApp(tester, startAccount: DemoAccounts.farmer);

      await _openMore(tester);
      await tester.tap(byTestId(TestIds.settingsMoneyButton));
      await tester.pumpAndSettle();
      expect(byTestId(TestIds.moneyScreen), findsOneWidget);

      await _androidBack(tester);

      expect(byTestId(TestIds.settingsScreen), findsOneWidget);
      expect(byTestId(TestIds.homeScreen), findsNothing);
    });

    testWidgets('a link straight to Money still has a way out', (
      WidgetTester tester,
    ) async {
      // Nothing was opened before Money, which is what a deep link does.
      await pumpHarvestlyApp(
        tester,
        startAccount: DemoAccounts.farmer,
        startLocation: '/money',
      );
      expect(byTestId(TestIds.moneyScreen), findsOneWidget);

      await _androidBack(tester);

      expect(byTestId(TestIds.homeScreen), findsOneWidget);
    });
  });

  group('leaving the Forecast', () {
    testWidgets('the weather card opens it and back comes home', (
      WidgetTester tester,
    ) async {
      await pumpHarvestlyApp(tester, startAccount: DemoAccounts.farmer);

      await tester.tap(byTestId(TestIds.homeWeatherForecastLink));
      await tester.pumpAndSettle();
      expect(byTestId(TestIds.forecastScreen), findsOneWidget);

      await _androidBack(tester);

      expect(byTestId(TestIds.homeScreen), findsOneWidget);
    });

    testWidgets('a link straight to the Forecast still has a way out', (
      WidgetTester tester,
    ) async {
      await pumpHarvestlyApp(
        tester,
        startAccount: DemoAccounts.farmer,
        startLocation: '/weather',
      );
      expect(byTestId(TestIds.forecastScreen), findsOneWidget);

      await _androidBack(tester);

      expect(byTestId(TestIds.homeScreen), findsOneWidget);
    });
  });

  testWidgets('a quick sale ends on a screen back still works from', (
    WidgetTester tester,
  ) async {
    await pumpHarvestlyApp(tester, startAccount: DemoAccounts.farmer);

    // Fields → Field 2 → Tomato → Mark as harvested.
    await tester.tap(byTestId(TestIds.tabFieldsButton));
    await tester.pumpAndSettle();
    await tester.tap(byTestId(TestIds.fieldsListItem(2)));
    await tester.pumpAndSettle();
    await tester.tap(byTestId(TestIds.fieldDetailCropItem(1)));
    await tester.pumpAndSettle();

    await tester.ensureVisible(byTestId(TestIds.cropDetailHarvestButton));
    await tester.pumpAndSettle();
    await tester.tap(byTestId(TestIds.cropDetailHarvestButton));
    await tester.pumpAndSettle();
    await tester.enterText(byTestId(TestIds.harvestDialogAmountInput), '12.5');
    await tester.tap(byTestId(TestIds.harvestDialogSaveButton));
    await tester.pumpAndSettle();

    // Record sale, in the snackbar, opens the form filled in.
    await tester.tap(byTestId(TestIds.harvestSnackbarRecordSaleButton));
    await tester.pumpAndSettle();
    expect(byTestId(TestIds.moneyFormScreen), findsOneWidget);

    await tester.enterText(byTestId(TestIds.moneyFormAmountInput), '500');
    await tester.pumpAndSettle();
    await tester.tap(byTestId(TestIds.moneyFormSaveButton));
    await tester.pumpAndSettle();

    // Whatever the save landed on, back has somewhere to go: one of
    // Harvestly's own screens is still up, so the app was never closed.
    await _androidBack(tester);
    final Iterable<String> screens = tester
        .widgetList(
          find.byWidgetPredicate(
            (Widget widget) =>
                widget is TestId && widget.id.endsWith('_screen'),
          ),
        )
        .map((Widget widget) => (widget as TestId).id);

    expect(screens, isNotEmpty);
    expect(byTestId(TestIds.moneyFormScreen), findsNothing);
  });

  testWidgets('the month Money is on is dropped at logout', (
    WidgetTester tester,
  ) async {
    final TestAppParts parts = await pumpHarvestlyApp(
      tester,
      startAccount: DemoAccounts.farmer,
    );

    await tester.tap(byTestId(TestIds.homeStatProfitCard));
    await tester.pumpAndSettle();
    await tester.tap(byTestId(TestIds.moneyMonthPrevButton));
    await tester.pumpAndSettle();
    expect(MoneyScreen.chosenMonth, isNotNull);

    await parts.login.logOut();
    await tester.pumpAndSettle();

    expect(MoneyScreen.chosenMonth, isNull);
    // The next account therefore starts on its own month.
    expect(MoneyScreen.month, DateTime(2026, 11));
  });
}
