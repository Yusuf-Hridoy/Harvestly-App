import 'package:material_ui/material_ui.dart';

import '../../../app/app_colors.dart';
import '../../../app/app_theme.dart';
import '../../../data/money_models.dart';
import '../../../data/money_rules.dart';
import '../../../shared/logic/date_text.dart';
import '../../../shared/testing/test_id_wrapper.dart';
import '../../../shared/testing/test_ids.dart';

/// One line of the Money list.
class MoneyEntryRow extends StatelessWidget {
  const MoneyEntryRow({
    super.key,
    required this.number,
    required this.entry,
    required this.linkName,
    required this.onOpen,
  });

  /// Where this row sits on screen, counting from 1. It names the test IDs.
  final int number;

  final MoneyEntry entry;

  /// The name of what the entry is linked to, or "General".
  final String linkName;

  final VoidCallback onOpen;

  /// The icon that goes with a category.
  static IconData iconFor(MoneyCategory category) => switch (category) {
    MoneyCategory.eggs => Icons.egg_outlined,
    MoneyCategory.milk => Icons.local_drink_outlined,
    MoneyCategory.crops => Icons.grass_rounded,
    MoneyCategory.animals => Icons.pets_rounded,
    MoneyCategory.otherIncome => Icons.payments_outlined,
    MoneyCategory.feed => Icons.rice_bowl_outlined,
    MoneyCategory.seeds => Icons.spa_outlined,
    MoneyCategory.medicine => Icons.medical_services_outlined,
    MoneyCategory.tools => Icons.handyman_outlined,
    MoneyCategory.labour => Icons.groups_outlined,
    MoneyCategory.otherExpense => Icons.receipt_long_outlined,
  };

  /// "Flock A · 24 Nov · 120 eggs". The quantity is left out when empty.
  static String lineFor(MoneyEntry entry, String linkName) => <String>[
    linkName,
    DateText.dayMonth(entry.date),
    if (entry.quantity.isNotEmpty) entry.quantity,
  ].join(' · ');

  @override
  Widget build(BuildContext context) {
    final AppColorSet colors = context.colors;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final bool income = entry.isIncome;

    return TestId(
      TestIds.moneyEntry(number),
      merge: true,
      child: InkWell(
        onTap: onOpen,
        borderRadius: BorderRadius.circular(AppSizes.cardRadius),
        child: Container(
          constraints: const BoxConstraints(minHeight: AppSizes.minTapTarget),
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
          child: Row(
            children: <Widget>[
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: income ? colors.incomeSoft : colors.secondarySoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  iconFor(entry.category),
                  size: 20,
                  color: income ? colors.income : colors.onSecondarySoft,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    TestId(
                      TestIds.moneyEntryTitle(number),
                      child: Text(
                        entry.category.rowTitle,
                        style: textTheme.bodyLarge,
                      ),
                    ),
                    const SizedBox(height: 2),
                    TestId(
                      TestIds.moneyEntryLine(number),
                      child: Text(
                        lineFor(entry, linkName),
                        style: textTheme.bodySmall?.copyWith(
                          color: colors.textMuted,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              TestId(
                TestIds.moneyEntryAmount(number),
                child: Text(
                  MoneyRules.signedAmount(entry),
                  style: textTheme.titleSmall?.copyWith(
                    color: income ? colors.income : colors.text,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
