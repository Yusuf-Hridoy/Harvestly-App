import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/app_colors.dart';
import '../../app/app_routes.dart';
import '../../app/app_theme.dart';
import '../../data/farm_repository.dart';
import '../../data/money_models.dart';
import '../../data/money_rules.dart';
import '../../shared/logic/app_clock.dart';
import '../../shared/logic/back_navigation.dart';
import '../../shared/logic/date_text.dart';
import '../../shared/testing/test_id_wrapper.dart';
import '../../shared/testing/test_ids.dart';
import 'widgets/money_entry_row.dart';
import 'widgets/money_totals_card.dart';

/// Which entries the list is showing.
enum MoneyFilter {
  all('All', null),
  income('Income', MoneyKind.income),
  expenses('Expenses', MoneyKind.expense);

  const MoneyFilter(this.label, this.kind);

  /// The chip text, without the count.
  final String label;

  /// The kind this chip shows, or null for All.
  final MoneyKind? kind;
}

/// The money record: one month of totals and the entries behind them.
class MoneyScreen extends StatefulWidget {
  const MoneyScreen({super.key});

  /// The month the screen is on.
  ///
  /// Kept on the class, not in the state, so going into an entry and back
  /// stays on the same month, and so saving an entry can bring the screen
  /// to that entry's month. It starts again at this month when the app is
  /// started again, which is what the brief asks for.
  static DateTime? chosenMonth;

  /// Sends the screen to the month this date is in.
  static void showMonthOf(DateTime date) =>
      chosenMonth = MoneyRules.monthStart(date);

  /// The month to show: the one that was picked, or this one.
  static DateTime get month =>
      chosenMonth ?? MoneyRules.monthStart(AppClock.today());

  @override
  State<MoneyScreen> createState() => _MoneyScreenState();
}

class _MoneyScreenState extends State<MoneyScreen> {
  MoneyFilter _filter = MoneyFilter.all;

  /// "Nothing recorded in November 2026."
  static String emptyMonthText(DateTime month) =>
      'Nothing recorded in ${DateText.monthYearLong(month)}.';

  @override
  Widget build(BuildContext context) {
    final FarmRepository repository = context.watch<FarmRepository>();
    final AppColorSet colors = context.colors;

    final DateTime month = MoneyScreen.month;
    final List<MoneyEntry> all = repository.money;
    final List<MoneyEntry> thisMonth = MoneyRules.inMonth(all, month);
    final List<MoneyEntry> shown = MoneyRules.sorted(
      MoneyRules.ofKind(thisMonth, _filter.kind),
    );

    final DateTime thisMonthStart = MoneyRules.monthStart(AppClock.today());
    final DateTime oldest = MoneyRules.oldestMonth(all);
    final bool canGoBack = month.isAfter(oldest);
    final bool canGoForward = month.isBefore(thisMonthStart);

    return PopScope<Object?>(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (didPop) return;
        BackTo.popOrHome(context);
      },
      child: Scaffold(
        appBar: AppBar(
          leading: TestId(
            TestIds.moneyBackButton,
            merge: true,
            child: IconButton(
              tooltip: 'Back',
              onPressed: () => BackTo.popOrHome(context),
              icon: const Icon(Icons.arrow_back_rounded),
            ),
          ),
          title: const Text('Money'),
          actions: <Widget>[
            TestId(
              TestIds.moneyAddButton,
              merge: true,
              child: IconButton(
                tooltip: 'Add money entry',
                onPressed: () => context.push(AppRoutes.moneyNew),
                icon: const Icon(Icons.add_rounded),
              ),
            ),
            const SizedBox(width: 4),
          ],
        ),
        body: TestId(
          TestIds.moneyScreen,
          container: true,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSizes.screenPadding,
              8,
              AppSizes.screenPadding,
              28,
            ),
            children: <Widget>[
              MoneyTotalsCard(
                month: month,
                income: MoneyRules.incomeIn(all, month),
                expenses: MoneyRules.expensesIn(all, month),
                onPrevious: canGoBack
                    ? () => setState(
                        () => MoneyScreen.chosenMonth = MoneyRules.monthBack(
                          month,
                          1,
                        ),
                      )
                    : null,
                onNext: canGoForward
                    ? () => setState(
                        () => MoneyScreen.chosenMonth = MoneyRules.monthBack(
                          month,
                          -1,
                        ),
                      )
                    : null,
              ),
              const SizedBox(height: 14),
              Row(
                children: <Widget>[
                  Expanded(
                    child: _FilterChips(
                      chosen: _filter,
                      countOf: (MoneyFilter filter) =>
                          MoneyRules.ofKind(thisMonth, filter.kind).length,
                      onPick: (MoneyFilter filter) =>
                          setState(() => _filter = filter),
                    ),
                  ),
                  TestId(
                    TestIds.moneyChartsLink,
                    merge: true,
                    child: TextButton(
                      onPressed: () => context.push(AppRoutes.moneyCharts),
                      child: const Text('Charts'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              if (thisMonth.isEmpty)
                _EmptyMonth(
                  text: emptyMonthText(month),
                  onAdd: () => context.push(AppRoutes.moneyNew),
                )
              else if (shown.isEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 24, 4, 12),
                  child: TestId(
                    TestIds.moneyFilterEmptyText,
                    child: Text(
                      _filter == MoneyFilter.income
                          ? 'No income this month.'
                          : 'No expenses this month.',
                      style: Theme.of(context).textTheme.bodyMedium
                          ?.copyWith(color: colors.textMuted),
                    ),
                  ),
                )
              else
                for (int at = 0; at < shown.length; at++)
                  MoneyEntryRow(
                    number: at + 1,
                    entry: shown[at],
                    linkName: repository.moneyLinkNameFor(shown[at]),
                    onOpen: () =>
                        context.push(AppRoutes.moneyEdit(shown[at].id)),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The three filter chips, each with how many entries it covers this month.
class _FilterChips extends StatelessWidget {
  const _FilterChips({
    required this.chosen,
    required this.countOf,
    required this.onPick,
  });

  final MoneyFilter chosen;
  final int Function(MoneyFilter filter) countOf;
  final void Function(MoneyFilter filter) onPick;

  static const Map<MoneyFilter, String> _testIds = <MoneyFilter, String>{
    MoneyFilter.all: TestIds.moneyFilterAllChip,
    MoneyFilter.income: TestIds.moneyFilterIncomeChip,
    MoneyFilter.expenses: TestIds.moneyFilterExpenseChip,
  };

  @override
  Widget build(BuildContext context) {
    final AppColorSet colors = context.colors;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: <Widget>[
        for (final MoneyFilter filter in MoneyFilter.values)
          TestId(
            _testIds[filter]!,
            merge: true,
            child: InkWell(
              onTap: () => onPick(filter),
              borderRadius: BorderRadius.circular(999),
              child: Container(
                constraints: const BoxConstraints(
                  minHeight: AppSizes.minTapTarget,
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: filter == chosen
                      ? colors.secondarySoft
                      : colors.surface,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: filter == chosen ? colors.secondary : colors.border,
                    width: AppSizes.borderWidth,
                  ),
                ),
                child: Text(
                  '${filter.label} ${countOf(filter)}',
                  style: textTheme.labelLarge?.copyWith(
                    color: filter == chosen
                        ? colors.onSecondarySoft
                        : colors.textMuted,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Shown when the chosen month has nothing in it at all.
class _EmptyMonth extends StatelessWidget {
  const _EmptyMonth({required this.text, required this.onAdd});

  final String text;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final AppColorSet colors = context.colors;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return TestId(
      TestIds.moneyEmptyState,
      container: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 40, 8, 8),
        child: Column(
          children: <Widget>[
            Icon(
              Icons.account_balance_wallet_outlined,
              size: 48,
              color: colors.textMuted,
            ),
            const SizedBox(height: 16),
            Text(
              text,
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(color: colors.textMuted),
            ),
            const SizedBox(height: 20),
            TestId(
              TestIds.moneyEmptyAddButton,
              merge: true,
              child: FilledButton(
                onPressed: onAdd,
                child: const Text('Add entry'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
