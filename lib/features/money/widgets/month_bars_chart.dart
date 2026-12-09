import 'package:material_ui/material_ui.dart';

import '../../../app/app_colors.dart';
import '../../../app/app_theme.dart';
import '../../../data/money_rules.dart';
import '../../../shared/logic/date_text.dart';
import '../../../shared/testing/test_id_wrapper.dart';
import '../../../shared/testing/test_ids.dart';

/// One month's two totals, as the chart needs them.
class MonthBars {
  const MonthBars({
    required this.month,
    required this.income,
    required this.expenses,
  });

  final DateTime month;
  final int income;
  final int expenses;

  /// "Nov 2026 · In Tk 18,650 · Out Tk 6,250", the line under the chart and
  /// the month's accessible label.
  String get line =>
      '${DateText.monthYearShort(month)} · In ${MoneyRules.money(income)} · '
      'Out ${MoneyRules.money(expenses)}';
}

/// Six months of income and expenses, drawn with plain widgets.
///
/// Every bar is a real element with its own test ID, which a painted chart
/// could not give. Tapping a month picks it.
class MonthBarsChart extends StatelessWidget {
  const MonthBarsChart({
    super.key,
    required this.months,
    required this.selected,
    required this.onPick,
  });

  /// Oldest first.
  final List<MonthBars> months;

  /// Which month is picked, counting from 0 at the oldest.
  final int selected;

  final void Function(int at) onPick;

  /// How tall the tallest bar is.
  static const double chartHeight = 140;

  /// The tallest value in the whole chart, which every bar is measured
  /// against. Zero when every month is empty.
  static int tallest(List<MonthBars> months) {
    int most = 0;
    for (final MonthBars month in months) {
      if (month.income > most) most = month.income;
      if (month.expenses > most) most = month.expenses;
    }
    return most;
  }

  /// How tall one bar is. A value of zero draws nothing at all.
  static double barHeight(int value, int most) {
    if (value <= 0 || most <= 0) return 0;
    return value / most * chartHeight;
  }

  @override
  Widget build(BuildContext context) {
    final AppColorSet colors = context.colors;
    final int most = tallest(months);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            _Key(color: colors.income, label: 'Income'),
            const SizedBox(width: 16),
            _Key(color: colors.secondary, label: 'Expenses'),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: <Widget>[
            for (int at = 0; at < months.length; at++)
              Expanded(
                child: _MonthGroup(
                  number: at + 1,
                  bars: months[at],
                  most: most,
                  picked: at == selected,
                  onTap: () => onPick(at),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// One month: its two bars and its label, as one tappable element.
class _MonthGroup extends StatelessWidget {
  const _MonthGroup({
    required this.number,
    required this.bars,
    required this.most,
    required this.picked,
    required this.onTap,
  });

  final int number;
  final MonthBars bars;
  final int most;
  final bool picked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppColorSet colors = context.colors;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return TestId(
      TestIds.moneyChartMonth(number),
      merge: true,
      // The line the chart shows for this month is also its label, so a
      // test can read every month without tapping each one.
      child: Semantics(
        label: bars.line,
        button: true,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                SizedBox(
                  height: MonthBarsChart.chartHeight,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: <Widget>[
                      _Bar(
                        testId: TestIds.moneyChartMonthIncomeBar(number),
                        height: MonthBarsChart.barHeight(bars.income, most),
                        color: picked ? colors.income : colors.incomeSoft,
                      ),
                      const SizedBox(width: 4),
                      _Bar(
                        testId: TestIds.moneyChartMonthExpenseBar(number),
                        height: MonthBarsChart.barHeight(bars.expenses, most),
                        color: picked ? colors.secondary : colors.secondarySoft,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                // The month's own line already names the month, so this
                // small label is kept out of the accessible label and the
                // Android content description stays one clean sentence.
                ExcludeSemantics(
                  child: Text(
                    DateText.monthYearShort(bars.month).split(' ').first,
                    style: textTheme.bodySmall?.copyWith(
                      color: picked ? colors.text : colors.textMuted,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One bar. A value of zero still leaves its slot, so the months line up.
class _Bar extends StatelessWidget {
  const _Bar({required this.testId, required this.height, required this.color});

  final String testId;
  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return TestId(
      testId,
      container: true,
      child: Container(
        width: 14,
        height: height,
        decoration: BoxDecoration(
          color: color,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
        ),
      ),
    );
  }
}

/// One entry of the small legend above the chart.
class _Key extends StatelessWidget {
  const _Key({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: context.colors.textMuted),
        ),
      ],
    );
  }
}
