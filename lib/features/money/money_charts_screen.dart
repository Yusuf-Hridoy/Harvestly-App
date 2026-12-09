import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/app_colors.dart';
import '../../app/app_routes.dart';
import '../../app/app_theme.dart';
import '../../data/farm_repository.dart';
import '../../data/money_models.dart';
import '../../data/money_rules.dart';
import '../../shared/logic/date_text.dart';
import '../../shared/testing/test_id_wrapper.dart';
import '../../shared/testing/test_ids.dart';
import 'money_screen.dart';
import 'widgets/category_bars.dart';
import 'widgets/month_bars_chart.dart';

/// Two hand-drawn charts: six months of income and expenses, and what the
/// chosen month was spent on.
class MoneyChartsScreen extends StatefulWidget {
  const MoneyChartsScreen({super.key});

  @override
  State<MoneyChartsScreen> createState() => _MoneyChartsScreenState();
}

class _MoneyChartsScreenState extends State<MoneyChartsScreen> {
  /// Which month of the six is picked, 0 being the oldest. The month the
  /// Money screen was on is picked at first, which is the newest one here.
  int _picked = MoneyRules.chartMonths - 1;

  @override
  Widget build(BuildContext context) {
    final FarmRepository repository = context.watch<FarmRepository>();
    final AppColorSet colors = context.colors;
    final TextTheme textTheme = Theme.of(context).textTheme;

    final List<MoneyEntry> all = repository.money;
    final DateTime newest = MoneyScreen.month;
    final List<MonthBars> months = <MonthBars>[
      for (int back = MoneyRules.chartMonths - 1; back >= 0; back--)
        _barsFor(all, MoneyRules.monthBack(newest, back)),
    ];
    final MonthBars chosen = months[_picked];
    final List<({MoneyCategory category, int amount})> spending =
        MoneyRules.spendingByCategory(all, chosen.month);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () => context.go(AppRoutes.money),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: const Text('Money charts'),
      ),
      body: TestId(
        TestIds.moneyChartsScreen,
        container: true,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSizes.screenPadding,
            12,
            AppSizes.screenPadding,
            28,
          ),
          children: <Widget>[
            Text('Last 6 months', style: textTheme.titleMedium),
            const SizedBox(height: 12),
            MonthBarsChart(
              months: months,
              selected: _picked,
              onPick: (int at) => setState(() => _picked = at),
            ),
            const SizedBox(height: 12),
            TestId(
              TestIds.moneyChartSelectedText,
              child: Text(
                chosen.line,
                style: textTheme.bodyMedium?.copyWith(color: colors.textMuted),
              ),
            ),
            const SizedBox(height: 28),
            Text(
              'Spending by type · ${DateText.monthYearShort(chosen.month)}',
              style: textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            CategoryBars(rows: spending, month: chosen.month),
          ],
        ),
      ),
    );
  }

  MonthBars _barsFor(List<MoneyEntry> all, DateTime month) => MonthBars(
    month: month,
    income: MoneyRules.incomeIn(all, month),
    expenses: MoneyRules.expensesIn(all, month),
  );
}
