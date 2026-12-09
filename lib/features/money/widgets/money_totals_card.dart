import 'package:material_ui/material_ui.dart';

import '../../../app/app_colors.dart';
import '../../../app/app_theme.dart';
import '../../../data/money_rules.dart';
import '../../../shared/logic/date_text.dart';
import '../../../shared/testing/test_id_wrapper.dart';
import '../../../shared/testing/test_ids.dart';

/// The card at the top of Money: the month switcher and the three totals.
class MoneyTotalsCard extends StatelessWidget {
  const MoneyTotalsCard({
    super.key,
    required this.month,
    required this.income,
    required this.expenses,
    required this.onPrevious,
    required this.onNext,
  });

  final DateTime month;
  final int income;
  final int expenses;

  /// Null when there is nothing older to show, which greys the arrow out.
  final VoidCallback? onPrevious;

  /// Null on the current month, because Harvestly has no future months.
  final VoidCallback? onNext;

  /// Income minus expenses.
  int get profit => income - expenses;

  /// The color rule: income above zero, plain text at exactly zero, error
  /// below zero.
  static Color profitColor(int profit, AppColorSet colors) {
    if (profit > 0) return colors.income;
    if (profit < 0) return colors.error;
    return colors.text;
  }

  @override
  Widget build(BuildContext context) {
    final AppColorSet colors = context.colors;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(AppSizes.cardRadius),
        border: Border.all(color: colors.border, width: AppSizes.borderWidth),
      ),
      child: Column(
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              TestId(
                TestIds.moneyMonthPrevButton,
                merge: true,
                child: IconButton(
                  tooltip: 'Month before',
                  onPressed: onPrevious,
                  icon: const Icon(Icons.chevron_left_rounded),
                ),
              ),
              Expanded(
                child: TestId(
                  TestIds.moneyMonthText,
                  child: Text(
                    DateText.monthYearLong(month),
                    textAlign: TextAlign.center,
                    style: textTheme.titleMedium,
                  ),
                ),
              ),
              TestId(
                TestIds.moneyMonthNextButton,
                merge: true,
                child: IconButton(
                  tooltip: 'Month after',
                  onPressed: onNext,
                  icon: const Icon(Icons.chevron_right_rounded),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: <Widget>[
              Expanded(
                child: _Total(
                  label: 'Income',
                  amount: MoneyRules.money(income),
                  color: colors.income,
                  testId: TestIds.moneyIncomeTotalText,
                ),
              ),
              Expanded(
                child: _Total(
                  label: 'Expenses',
                  amount: MoneyRules.money(expenses),
                  color: colors.secondary,
                  testId: TestIds.moneyExpenseTotalText,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Divider(color: colors.border, height: 1),
          const SizedBox(height: 14),
          Text(
            'Profit',
            style: textTheme.bodyMedium?.copyWith(color: colors.textMuted),
          ),
          const SizedBox(height: 4),
          TestId(
            TestIds.moneyProfitText,
            child: Text(
              MoneyRules.profit(profit),
              style: textTheme.displaySmall?.copyWith(
                color: profitColor(profit, colors),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One of the two totals above the line.
class _Total extends StatelessWidget {
  const _Total({
    required this.label,
    required this.amount,
    required this.color,
    required this.testId,
  });

  final String label;
  final String amount;
  final Color color;
  final String testId;

  @override
  Widget build(BuildContext context) {
    final AppColorSet colors = context.colors;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: textTheme.bodySmall?.copyWith(color: colors.textMuted),
        ),
        const SizedBox(height: 2),
        TestId(
          testId,
          child: Text(
            amount,
            style: textTheme.titleLarge?.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}
