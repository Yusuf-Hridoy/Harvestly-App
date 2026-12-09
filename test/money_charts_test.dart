import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:harvestly/data/demo_accounts.dart';
import 'package:harvestly/features/money/money_screen.dart';
import 'package:harvestly/features/money/widgets/month_bars_chart.dart';
import 'package:harvestly/shared/logic/app_clock.dart';
import 'package:harvestly/shared/testing/test_ids.dart';
import 'package:material_ui/material_ui.dart' show Container;

import 'helpers/pump_harvestly_app.dart';

/// Today for every test here: Wednesday 25 November 2026.
final DateTime _today = DateTime(2026, 11, 25, 9);

/// Opens Money, then the charts.
Future<void> _openCharts(WidgetTester tester) async {
  await tester.tap(byTestId(TestIds.homeStatProfitCard));
  await tester.pumpAndSettle();
  await tester.tap(byTestId(TestIds.moneyChartsLink));
  await tester.pumpAndSettle();
}

/// How tall the bar carrying this ID is drawn.
double _barHeight(WidgetTester tester, String testId) => tester
    .widget<Container>(
      find.descendant(of: byTestId(testId), matching: find.byType(Container)),
    )
    .constraints!
    .maxHeight;

/// The label a test can read without tapping the month. It is read off the
/// same node that carries the test ID, which is what Appium sees as the
/// element's content description.
String _monthLabel(WidgetTester tester, int number) {
  final String id = TestIds.moneyChartMonth(number);
  final SemanticsNode start = tester.getSemantics(byTestId(id));
  String? found;
  void walk(SemanticsNode node) {
    if (node.identifier == id) found = node.label;
    node.visitChildren((SemanticsNode child) {
      walk(child);
      return true;
    });
  }

  walk(start);
  return found ?? '';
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

  group('bar heights', () {
    test('every bar is measured against the tallest of the twelve', () {
      final List<MonthBars> months = <MonthBars>[
        MonthBars(month: _june, income: 9200, expenses: 7400),
        MonthBars(month: _july, income: 18650, expenses: 6250),
      ];

      expect(MonthBarsChart.tallest(months), 18650);
      expect(
        MonthBarsChart.barHeight(18650, 18650),
        MonthBarsChart.chartHeight,
      );
      expect(
        MonthBarsChart.barHeight(9325, 18650),
        MonthBarsChart.chartHeight / 2,
      );
    });

    test('a month with nothing draws no bar at all', () {
      expect(MonthBarsChart.barHeight(0, 18650), 0);
      // Nothing anywhere means nothing to measure against.
      expect(MonthBarsChart.barHeight(100, 0), 0);
    });
  });

  group('the charts screen', () {
    testWidgets('six months are drawn, oldest first', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      await pumpHarvestlyApp(tester, startAccount: DemoAccounts.farmer);
      await _openCharts(tester);

      expect(byTestId(TestIds.moneyChartsScreen), findsOneWidget);
      for (int month = 1; month <= 6; month++) {
        expect(byTestId(TestIds.moneyChartMonth(month)), findsOneWidget);
      }
      expect(byTestId(TestIds.moneyChartMonth(7)), findsNothing);

      expect(_monthLabel(tester, 1), 'Jun 2026 · In Tk 9,200 · Out Tk 7,400');
      expect(_monthLabel(tester, 6), 'Nov 2026 · In Tk 18,650 · Out Tk 6,250');
      semantics.dispose();
    });

    testWidgets('this month is picked at first', (WidgetTester tester) async {
      await pumpHarvestlyApp(tester, startAccount: DemoAccounts.farmer);
      await _openCharts(tester);

      expect(
        textOfTestId(tester, TestIds.moneyChartSelectedText),
        'Nov 2026 · In Tk 18,650 · Out Tk 6,250',
      );
    });

    testWidgets('the bars are as tall as their share of the biggest', (
      WidgetTester tester,
    ) async {
      await pumpHarvestlyApp(tester, startAccount: DemoAccounts.farmer);
      await _openCharts(tester);

      // Tk 18,650 is the biggest of all twelve bars, so it is full height.
      final double income = _barHeight(
        tester,
        TestIds.moneyChartMonthIncomeBar(6),
      );
      final double expenses = _barHeight(
        tester,
        TestIds.moneyChartMonthExpenseBar(6),
      );

      expect(income, MonthBarsChart.chartHeight);
      expect(
        expenses,
        closeTo(6250 / 18650 * MonthBarsChart.chartHeight, 0.01),
      );
    });

    testWidgets('tapping another month changes the line and the spending', (
      WidgetTester tester,
    ) async {
      await pumpHarvestlyApp(tester, startAccount: DemoAccounts.farmer);
      await _openCharts(tester);

      await tester.tap(byTestId(TestIds.moneyChartMonth(5)));
      await tester.pumpAndSettle();

      expect(
        textOfTestId(tester, TestIds.moneyChartSelectedText),
        'Oct 2026 · In Tk 15,900 · Out Tk 6,600',
      );
      // October has one feed bill and nothing else.
      expect(textOfTestId(tester, TestIds.moneyCategoryName(1)), 'Feed');
      expect(textOfTestId(tester, TestIds.moneyCategoryAmount(1)), 'Tk 6,600');
      expect(byTestId(TestIds.moneyCategory(2)), findsNothing);
    });

    testWidgets('spending by type is largest first', (
      WidgetTester tester,
    ) async {
      await pumpHarvestlyApp(tester, startAccount: DemoAccounts.farmer);
      await _openCharts(tester);

      expect(textOfTestId(tester, TestIds.moneyCategoryName(1)), 'Feed');
      expect(textOfTestId(tester, TestIds.moneyCategoryAmount(1)), 'Tk 3,150');
      expect(textOfTestId(tester, TestIds.moneyCategoryName(2)), 'Medicine');
      expect(textOfTestId(tester, TestIds.moneyCategoryAmount(2)), 'Tk 1,450');
      expect(textOfTestId(tester, TestIds.moneyCategoryName(3)), 'Labour');
      expect(textOfTestId(tester, TestIds.moneyCategoryName(4)), 'Seeds');
      expect(textOfTestId(tester, TestIds.moneyCategoryName(5)), 'Tools');
      expect(byTestId(TestIds.moneyCategory(6)), findsNothing);
    });

    testWidgets('a month with no spending says so', (
      WidgetTester tester,
    ) async {
      final TestAppParts parts = await pumpHarvestlyApp(
        tester,
        startAccount: DemoAccounts.farmer,
      );
      await parts.farm.deleteMoney('money-m1-out');
      await tester.pumpAndSettle();

      await _openCharts(tester);
      await tester.tap(byTestId(TestIds.moneyChartMonth(5)));
      await tester.pumpAndSettle();

      expect(
        textOfTestId(tester, TestIds.moneyCategoryEmptyText),
        'No spending in Oct 2026.',
      );
    });
  });
}

final DateTime _june = DateTime(2026, 6);
final DateTime _july = DateTime(2026, 7);
