import 'package:material_ui/material_ui.dart';

import '../../../app/app_colors.dart';
import '../../../app/app_theme.dart';
import '../../../data/money_models.dart';
import '../../../data/money_rules.dart';
import '../../../shared/logic/date_text.dart';
import '../../../shared/testing/test_id_wrapper.dart';
import '../../../shared/testing/test_ids.dart';

/// Spending by type for one month: one row per expense category.
class CategoryBars extends StatelessWidget {
  const CategoryBars({super.key, required this.rows, required this.month});

  /// Largest first.
  final List<({MoneyCategory category, int amount})> rows;

  /// The month the rows are from, for the empty line.
  final DateTime month;

  @override
  Widget build(BuildContext context) {
    final AppColorSet colors = context.colors;
    final TextTheme textTheme = Theme.of(context).textTheme;

    if (rows.isEmpty) {
      return TestId(
        TestIds.moneyCategoryEmptyText,
        child: Text(
          'No spending in ${DateText.monthYearShort(month)}.',
          style: textTheme.bodyMedium?.copyWith(color: colors.textMuted),
        ),
      );
    }

    final int most = rows.first.amount;
    return Column(
      children: <Widget>[
        for (int at = 0; at < rows.length; at++)
          TestId(
            TestIds.moneyCategory(at + 1),
            container: true,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: TestId(
                          TestIds.moneyCategoryName(at + 1),
                          child: Text(
                            rows[at].category.label,
                            style: textTheme.bodyMedium,
                          ),
                        ),
                      ),
                      TestId(
                        TestIds.moneyCategoryAmount(at + 1),
                        child: Text(
                          MoneyRules.money(rows[at].amount),
                          style: textTheme.bodyMedium,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  // The widest bar is the biggest category, and the rest
                  // are measured against it.
                  FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: most <= 0 ? 0 : rows[at].amount / most,
                    child: Container(
                      height: 10,
                      decoration: BoxDecoration(
                        color: colors.secondary,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
