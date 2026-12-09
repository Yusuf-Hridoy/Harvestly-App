import '../shared/logic/app_clock.dart';
import 'money_models.dart';

/// Every money sum, limit and piece of money text in one place.
///
/// The screens only show what this works out, so the Money screen, the
/// charts and Home can never disagree about a total.
class MoneyRules {
  const MoneyRules._();

  /// What an entry with no link is called.
  static const String generalName = 'General';

  /// The smallest and largest amount one entry may hold, in whole Taka.
  static const int minAmount = 1;
  static const int maxAmount = 10000000;

  /// How long the quantity and the note may be.
  static const int quantityMaxLength = 30;
  static const int noteMaxLength = 120;

  /// How many months back the date picker goes.
  static const int datePickerYears = 3;

  /// How many months the chart shows.
  static const int chartMonths = 6;

  /// The minus sign Harvestly shows. It is the real minus (U+2212), not a
  /// hyphen, so it lines up with the digits.
  static const String minus = '−';

  /// "Tk 12,400": the letters Tk, a space, then the amount with a comma
  /// every three digits. Always a whole number.
  static String money(int amount) => 'Tk ${withCommas(amount.abs())}';

  /// "12,400": digits with a comma every three, no currency.
  static String withCommas(int amount) {
    final String digits = amount.abs().toString();
    final StringBuffer out = StringBuffer();
    for (int i = 0; i < digits.length; i++) {
      // A comma goes before every group of three counted from the right.
      if (i > 0 && (digits.length - i) % 3 == 0) out.write(',');
      out.write(digits[i]);
    }
    return out.toString();
  }

  /// "+ Tk 1,800" for income and "− Tk 2,400" for an expense, as the entry
  /// rows show it.
  static String signedAmount(MoneyEntry entry) =>
      '${entry.isIncome ? '+' : minus} ${money(entry.amount)}';

  /// "Tk 12,400" when the profit is zero or above, "− Tk 1,200" below.
  static String profit(int amount) =>
      amount < 0 ? '$minus ${money(amount)}' : money(amount);

  /// The first day of the month [when] falls in.
  static DateTime monthStart(DateTime when) => DateTime(when.year, when.month);

  /// The month [count] months before [month]. A negative count goes forward.
  static DateTime monthBack(DateTime month, int count) =>
      DateTime(month.year, month.month - count);

  /// Whether the two dates are in the same calendar month.
  static bool sameMonth(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month;

  /// The entries dated in one calendar month.
  static List<MoneyEntry> inMonth(List<MoneyEntry> entries, DateTime month) =>
      entries
          .where((MoneyEntry entry) => sameMonth(entry.date, month))
          .toList();

  /// The entries of one kind, or all of them when [kind] is null.
  static List<MoneyEntry> ofKind(List<MoneyEntry> entries, MoneyKind? kind) =>
      kind == null
      ? entries
      : entries.where((MoneyEntry entry) => entry.kind == kind).toList();

  /// Newest date first. Entries dated the same day show the newest first by
  /// when they were added.
  static List<MoneyEntry> sorted(List<MoneyEntry> entries) {
    final List<MoneyEntry> out = List<MoneyEntry>.of(entries)
      ..sort((MoneyEntry a, MoneyEntry b) {
        final int byDate = b.date.compareTo(a.date);
        return byDate != 0 ? byDate : b.createdAt.compareTo(a.createdAt);
      });
    return out;
  }

  /// Everything that came in during one month.
  static int incomeIn(List<MoneyEntry> entries, DateTime month) =>
      _sum(inMonth(entries, month), MoneyKind.income);

  /// Everything that went out during one month.
  static int expensesIn(List<MoneyEntry> entries, DateTime month) =>
      _sum(inMonth(entries, month), MoneyKind.expense);

  /// Income minus expenses for one month. Can be below zero.
  static int profitIn(List<MoneyEntry> entries, DateTime month) =>
      incomeIn(entries, month) - expensesIn(entries, month);

  /// What one month spent, per expense category, largest first.
  static List<({MoneyCategory category, int amount})> spendingByCategory(
    List<MoneyEntry> entries,
    DateTime month,
  ) {
    final Map<MoneyCategory, int> totals = <MoneyCategory, int>{};
    for (final MoneyEntry entry in inMonth(entries, month)) {
      if (entry.isIncome) continue;
      totals[entry.category] = (totals[entry.category] ?? 0) + entry.amount;
    }
    final List<({MoneyCategory category, int amount})> rows =
        <({MoneyCategory category, int amount})>[
          for (final MapEntry<MoneyCategory, int> row in totals.entries)
            (category: row.key, amount: row.value),
        ];
    rows.sort((
      ({MoneyCategory category, int amount}) a,
      ({MoneyCategory category, int amount}) b,
    ) {
      final int byAmount = b.amount.compareTo(a.amount);
      // Two equal amounts keep the order the categories are listed in, so
      // the rows never jump around between builds.
      return byAmount != 0
          ? byAmount
          : a.category.index.compareTo(b.category.index);
    });
    return rows;
  }

  /// The oldest month any entry is dated in, or this month when there are
  /// none. The month switcher stops here.
  static DateTime oldestMonth(List<MoneyEntry> entries) {
    DateTime oldest = monthStart(AppClock.today());
    for (final MoneyEntry entry in entries) {
      final DateTime month = monthStart(entry.date);
      if (month.isBefore(oldest)) oldest = month;
    }
    return oldest;
  }

  /// The error for an amount the user typed, or null when it is fine.
  ///
  /// [digits] is what they typed with the commas taken out.
  static String? amountError(String digits) {
    final String text = digits.trim();
    if (text.isEmpty) return 'Please enter an amount.';
    if (!RegExp(r'^[0-9]+$').hasMatch(text)) {
      return 'Use whole Taka only, like 1800.';
    }
    final int? amount = int.tryParse(text);
    if (amount == null || amount < minAmount) {
      return 'Amount must be at least Tk $minAmount.';
    }
    if (amount > maxAmount) {
      return 'Amount must be Tk ${withCommas(maxAmount)} or less.';
    }
    return null;
  }

  static int _sum(List<MoneyEntry> entries, MoneyKind kind) => entries
      .where((MoneyEntry entry) => entry.kind == kind)
      .fold(0, (int total, MoneyEntry entry) => total + entry.amount);
}
