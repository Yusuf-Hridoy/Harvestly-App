import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/app_colors.dart';
import '../../app/app_routes.dart';
import '../../app/app_theme.dart';
import '../../data/farm_models.dart';
import '../../data/farm_repository.dart';
import '../../data/money_models.dart';
import '../../data/money_rules.dart';
import '../../shared/logic/app_clock.dart';
import '../../shared/logic/back_navigation.dart';
import '../../shared/logic/date_text.dart';
import '../../shared/testing/test_id_wrapper.dart';
import '../../shared/testing/test_ids.dart';
import '../../shared/widgets/app_snackbar.dart';
import '../../shared/widgets/confirm_dialog.dart';
import '../../shared/widgets/discard_changes.dart';
import '../../shared/widgets/missing_item_screen.dart';
import '../tasks/widgets/link_picker_sheet.dart';
import 'money_screen.dart';

/// What another screen wants the form to start with.
///
/// "Record sale" after a harvest, and the Sell eggs and Sell milk links on
/// the production tabs, all open the ordinary Add form with some of it
/// already filled in. The amount is never filled in: only the farmer knows
/// what they were paid.
class MoneyPrefill {
  const MoneyPrefill({
    required this.kind,
    required this.category,
    this.quantity = '',
    this.link,
  });

  final MoneyKind kind;
  final MoneyCategory category;
  final String quantity;
  final MoneyLink? link;
}

/// Add money entry and Edit money entry. One screen does both.
class MoneyEntryFormScreen extends StatefulWidget {
  const MoneyEntryFormScreen({super.key, this.entryId, this.prefill});

  /// Null when adding.
  final String? entryId;

  /// What a quick sale filled in, or null for a plain Add.
  final MoneyPrefill? prefill;

  /// Shown when a link points at an entry that is not there.
  static const String missingMessage = 'That entry no longer exists.';

  static const String categoryError = 'Please pick a category.';

  @override
  State<MoneyEntryFormScreen> createState() => _MoneyEntryFormScreenState();
}

class _MoneyEntryFormScreenState extends State<MoneyEntryFormScreen> {
  final TextEditingController _amount = TextEditingController();
  final TextEditingController _quantity = TextEditingController();
  final TextEditingController _note = TextEditingController();

  MoneyKind _kind = MoneyKind.income;
  MoneyCategory? _category;
  late DateTime _date = AppClock.today();
  MoneyLink? _link;

  String? _amountError;
  String? _categoryError;

  /// True once this screen deleted the entry it was editing.
  ///
  /// The entry is gone from the repository before the move back to Money
  /// happens, and without this the screen would build once more, find
  /// nothing, and say "That entry no longer exists." over the "Entry
  /// deleted." message.
  bool _deletedHere = false;

  String _startAmount = '';
  String _startQuantity = '';
  String _startNote = '';
  MoneyKind _startKind = MoneyKind.income;
  MoneyCategory? _startCategory;
  late DateTime _startDate = AppClock.today();
  MoneyLink? _startLink;
  bool _loaded = false;

  bool get _isEdit => widget.entryId != null;

  /// What the user typed with the commas taken out.
  String get _digits => _amount.text.replaceAll(',', '');

  @override
  void dispose() {
    _amount.dispose();
    _quantity.dispose();
    _note.dispose();
    super.dispose();
  }

  /// Fills the form once: from the entry being edited, or from a quick
  /// sale's prefill.
  void _loadOnce(FarmRepository repository) {
    if (_loaded) return;
    _loaded = true;

    final String? id = widget.entryId;
    if (id != null) {
      final MoneyEntry? entry = repository.moneyById(id);
      if (entry == null) return;
      _kind = entry.kind;
      _category = entry.category;
      _amount.text = MoneyRules.withCommas(entry.amount);
      _quantity.text = entry.quantity;
      _note.text = entry.note;
      _date = entry.date;
      _link = entry.link;
    } else {
      final MoneyPrefill? prefill = widget.prefill;
      if (prefill != null) {
        _kind = prefill.kind;
        _category = prefill.category;
        _quantity.text = prefill.quantity;
        _link = prefill.link;
      }
    }

    // What the form started as, so leaving a form nobody changed asks
    // nothing, prefilled or not.
    _startAmount = _amount.text;
    _startQuantity = _quantity.text;
    _startNote = _note.text;
    _startKind = _kind;
    _startCategory = _category;
    _startDate = _date;
    _startLink = _link;
  }

  bool get _hasChanges =>
      _amount.text != _startAmount ||
      _quantity.text != _startQuantity ||
      _note.text != _startNote ||
      _kind != _startKind ||
      _category != _startCategory ||
      _date != _startDate ||
      _link != _startLink;

  Future<void> _pickDate() async {
    final DateTime today = AppClock.today();
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(
        today.year - MoneyRules.datePickerYears,
        today.month,
        today.day,
      ),
      // No future dates: money that has not moved yet is not a record.
      lastDate: today,
      helpText: 'Date',
    );
    if (picked != null && mounted) {
      setState(() => _date = AppClock.dateOnly(picked));
    }
  }

  Future<void> _pickLink(FarmRepository repository) async {
    final LinkChoice? choice = await LinkPickerSheet.show(
      context,
      fields: repository.fields,
      groups: repository.animals,
      crops: <CropInField>[
        for (final Field field in repository.fields)
          for (final Crop crop in field.crops) (field: field, crop: crop),
      ],
      chosen: _link,
    );
    if (choice == null || !mounted) return;
    setState(() => _link = choice.link);
  }

  /// Switching side clears the category, because no category belongs to
  /// both sides.
  void _pickKind(MoneyKind kind) {
    if (kind == _kind) return;
    setState(() {
      _kind = kind;
      _category = null;
      _categoryError = null;
    });
  }

  Future<void> _save() async {
    final String? amountError = MoneyRules.amountError(_digits);
    final String? categoryError = _category == null
        ? MoneyEntryFormScreen.categoryError
        : null;
    setState(() {
      _amountError = amountError;
      _categoryError = categoryError;
    });
    if (amountError != null || categoryError != null) return;

    final FarmRepository repository = context.read<FarmRepository>();
    final GoRouter router = GoRouter.of(context);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);

    final int amount = int.parse(_digits);
    final String quantity = _quantity.text.trim();
    final String note = _note.text.trim();
    final String? editId = widget.entryId;

    if (editId == null) {
      await repository.addMoney(
        kind: _kind,
        category: _category!,
        amount: amount,
        date: _date,
        quantity: quantity,
        link: _link,
        note: note,
      );
    } else {
      await repository.editMoney(
        entryId: editId,
        kind: _kind,
        category: _category!,
        amount: amount,
        date: _date,
        quantity: quantity,
        link: _link,
        note: note,
      );
    }

    // Money opens on the month the entry is dated in, so the entry that
    // was just saved is on screen.
    MoneyScreen.showMonthOf(_date);
    _goBack(router);
    AppSnackbar.showOn(
      messenger,
      editId == null ? 'Entry added.' : 'Entry updated.',
    );
  }

  Future<void> _delete(MoneyEntry entry) async {
    final bool confirmed = await ConfirmDialog.show(
      context,
      dialogTestId: TestIds.deleteMoneyDialog,
      title: 'Delete this entry?',
      message:
          '${entry.category.rowTitle}, ${MoneyRules.money(entry.amount)} on '
          "${DateText.dayMonthYear(entry.date)} will be removed. You can't "
          'undo this.',
      messageTestId: TestIds.deleteMoneyDialogMessageText,
      cancelLabel: 'Cancel',
      cancelTestId: TestIds.deleteMoneyDialogCancelButton,
      confirmLabel: 'Delete',
      confirmTestId: TestIds.deleteMoneyDialogConfirmButton,
      destructive: true,
    );
    if (!confirmed || !mounted) return;

    setState(() => _deletedHere = true);
    final FarmRepository repository = context.read<FarmRepository>();
    final GoRouter router = GoRouter.of(context);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    await repository.deleteMoney(entry.id);
    _goBack(router);
    AppSnackbar.showOn(messenger, 'Entry deleted.');
  }

  /// Leaves the screen, asking first when something was changed.
  Future<void> _leave() async {
    if (_hasChanges && !await DiscardChanges.confirm(context)) return;
    if (!mounted) return;
    BackTo.popOrMoney(context);
  }

  /// Goes back to whatever opened the form.
  ///
  /// The form is pushed, from Money or from a quick sale, so popping lands
  /// the user where they were. A deep link straight to the form has
  /// nothing behind it, and then Money is the right place to end up.
  void _goBack(GoRouter router) {
    if (router.canPop()) {
      router.pop();
    } else {
      router.go(AppRoutes.money);
    }
  }

  @override
  Widget build(BuildContext context) {
    final FarmRepository repository = context.watch<FarmRepository>();
    _loadOnce(repository);

    final MoneyEntry? entry = _isEdit
        ? repository.moneyById(widget.entryId!)
        : null;
    if (_isEdit && entry == null) {
      if (_deletedHere) return const SizedBox.shrink();
      return MissingItemScreen(
        message: MoneyEntryFormScreen.missingMessage,
        goTo: AppRoutes.money,
      );
    }

    final AppColorSet colors = context.colors;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final String title = _isEdit ? 'Edit money entry' : 'Add money entry';

    return PopScope<Object?>(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (didPop) return;
        _leave();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Back',
            onPressed: _leave,
            icon: const Icon(Icons.arrow_back_rounded),
          ),
          title: TestId(TestIds.moneyFormTitleText, child: Text(title)),
        ),
        body: TestId(
          TestIds.moneyFormScreen,
          container: true,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSizes.screenPadding,
              12,
              AppSizes.screenPadding,
              28,
            ),
            children: <Widget>[
              _KindSwitch(chosen: _kind, onPick: _pickKind),
              const SizedBox(height: 18),
              const _Label(text: 'Amount'),
              TestId(
                TestIds.moneyFormAmountInput,
                child: TextField(
                  controller: _amount,
                  keyboardType: TextInputType.number,
                  inputFormatters: <TextInputFormatter>[_CommaDigits()],
                  decoration: const InputDecoration(
                    prefixText: 'Tk ',
                    hintText: '1,800',
                  ),
                  onChanged: (String _) {
                    if (_amountError != null) {
                      setState(() => _amountError = null);
                    }
                  },
                ),
              ),
              _ErrorLine(
                testId: TestIds.moneyFormAmountErrorText,
                message: _amountError,
              ),
              const SizedBox(height: 16),
              TestId(
                TestIds.moneyFormCategoryHeadingText,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(2, 0, 0, 8),
                  child: Text(
                    _kind == MoneyKind.income
                        ? 'What was sold'
                        : 'What was it for',
                    style: textTheme.titleSmall,
                  ),
                ),
              ),
              _CategoryChips(
                kind: _kind,
                chosen: _category,
                onPick: (MoneyCategory category) => setState(() {
                  _category = category;
                  _categoryError = null;
                }),
              ),
              _ErrorLine(
                testId: TestIds.moneyFormCategoryErrorText,
                message: _categoryError,
              ),
              const SizedBox(height: 16),
              const _Label(text: 'Quantity'),
              TestId(
                TestIds.moneyFormQuantityInput,
                child: TextField(
                  controller: _quantity,
                  maxLength: MoneyRules.quantityMaxLength,
                  buildCounter: _noCounter,
                  decoration: InputDecoration(
                    // No category picked yet, or one with no obvious unit:
                    // the box stays empty rather than showing eggs.
                    hintText: _category?.quantityHint,
                  ),
                  onChanged: (String _) => setState(() {}),
                ),
              ),
              const SizedBox(height: 16),
              const _Label(text: 'Date'),
              TestId(
                TestIds.moneyFormDateInput,
                merge: true,
                child: OutlinedButton.icon(
                  onPressed: _pickDate,
                  icon: const Icon(Icons.calendar_today_outlined, size: 18),
                  label: Text(DateText.dayMonthYear(_date)),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                    alignment: Alignment.centerLeft,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const _Label(text: 'Linked to'),
              TestId(
                TestIds.moneyFormLinkInput,
                merge: true,
                child: OutlinedButton(
                  onPressed: () => _pickLink(repository),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                    alignment: Alignment.centerLeft,
                  ),
                  child: _LinkLabel(
                    name: _linkName(repository),
                    tag: _link?.kind.tag,
                    colors: colors,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const _Label(text: 'Note'),
              TestId(
                TestIds.moneyFormNoteInput,
                child: TextField(
                  controller: _note,
                  maxLines: 3,
                  maxLength: MoneyRules.noteMaxLength,
                  buildCounter: _noCounter,
                  decoration: const InputDecoration(
                    hintText: 'Anything worth remembering',
                  ),
                  onChanged: (String _) => setState(() {}),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(2, 4, 0, 0),
                child: TestId(
                  TestIds.moneyFormNoteCounterText,
                  child: Text(
                    '${_note.text.characters.length} / '
                    '${MoneyRules.noteMaxLength}',
                    style: textTheme.bodySmall?.copyWith(
                      color: colors.textMuted,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              TestId(
                TestIds.moneyFormSaveButton,
                merge: true,
                child: FilledButton(
                  onPressed: _save,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                  ),
                  child: const Text('Save'),
                ),
              ),
              const SizedBox(height: 10),
              TestId(
                TestIds.moneyFormCancelButton,
                merge: true,
                child: TextButton(
                  onPressed: _leave,
                  style: TextButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                  child: const Text('Cancel'),
                ),
              ),
              if (entry != null) ...<Widget>[
                const SizedBox(height: 18),
                TestId(
                  TestIds.moneyFormDeleteButton,
                  merge: true,
                  child: OutlinedButton.icon(
                    onPressed: () => _delete(entry),
                    icon: const Icon(Icons.delete_outline_rounded, size: 18),
                    label: const Text('Delete entry'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: colors.error,
                      side: BorderSide(
                        color: colors.error,
                        width: AppSizes.borderWidth,
                      ),
                      minimumSize: const Size.fromHeight(52),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// The name of what the form is linked to right now.
  String _linkName(FarmRepository repository) {
    final MoneyLink? link = _link;
    if (link == null) return MoneyRules.generalName;
    return repository.moneyLinkNameFor(
      MoneyEntry(
        id: '',
        kind: _kind,
        category: _category ?? MoneyCategory.otherIncome,
        amount: 0,
        date: _date,
        link: link,
        createdAt: _date,
      ),
    );
  }

  /// Hides Flutter's own counter. The note has one of its own with an ID.
  static Widget? _noCounter(
    BuildContext context, {
    required int currentLength,
    required bool isFocused,
    required int? maxLength,
  }) => null;
}

/// Keeps the amount as digits with a comma every three, as it is typed.
class _CommaDigits extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue before,
    TextEditingValue after,
  ) {
    final String digits = after.text.replaceAll(RegExp('[^0-9]'), '');
    if (digits.isEmpty) {
      return const TextEditingValue();
    }
    // More digits than the largest amount is refused outright, so the field
    // can never hold a number nothing could save.
    final String cut = digits.length > 8 ? digits.substring(0, 8) : digits;
    final String shown = MoneyRules.withCommas(int.parse(cut));
    return TextEditingValue(
      text: shown,
      selection: TextSelection.collapsed(offset: shown.length),
    );
  }
}

/// The Income and Expense sides at the top of the form.
class _KindSwitch extends StatelessWidget {
  const _KindSwitch({required this.chosen, required this.onPick});

  final MoneyKind chosen;
  final void Function(MoneyKind kind) onPick;

  @override
  Widget build(BuildContext context) {
    final AppColorSet colors = context.colors;

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: colors.border, width: AppSizes.borderWidth),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: _KindHalf(
              testId: TestIds.moneyFormIncomeOption,
              label: 'Income',
              selected: chosen == MoneyKind.income,
              background: colors.incomeSoft,
              foreground: colors.income,
              onTap: () => onPick(MoneyKind.income),
            ),
          ),
          Expanded(
            child: _KindHalf(
              testId: TestIds.moneyFormExpenseOption,
              label: 'Expense',
              selected: chosen == MoneyKind.expense,
              background: colors.secondarySoft,
              foreground: colors.onSecondarySoft,
              onTap: () => onPick(MoneyKind.expense),
            ),
          ),
        ],
      ),
    );
  }
}

class _KindHalf extends StatelessWidget {
  const _KindHalf({
    required this.testId,
    required this.label,
    required this.selected,
    required this.background,
    required this.foreground,
    required this.onTap,
  });

  final String testId;
  final String label;
  final bool selected;
  final Color background;
  final Color foreground;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppColorSet colors = context.colors;

    return TestId(
      testId,
      merge: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          height: AppSizes.minTapTarget,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? background : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelLarge
                ?.copyWith(color: selected ? foreground : colors.textMuted),
          ),
        ),
      ),
    );
  }
}

/// The category chips of whichever side is chosen.
class _CategoryChips extends StatelessWidget {
  const _CategoryChips({
    required this.kind,
    required this.chosen,
    required this.onPick,
  });

  final MoneyKind kind;
  final MoneyCategory? chosen;
  final void Function(MoneyCategory category) onPick;

  @override
  Widget build(BuildContext context) {
    final AppColorSet colors = context.colors;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: <Widget>[
        for (final MoneyCategory category in MoneyCategory.forKind(kind))
          TestId(
            TestIds.moneyFormCategoryChip(category.idPart),
            merge: true,
            child: InkWell(
              onTap: () => onPick(category),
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
                  color: category == chosen
                      ? colors.secondarySoft
                      : colors.surface,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: category == chosen
                        ? colors.secondary
                        : colors.border,
                    width: AppSizes.borderWidth,
                  ),
                ),
                child: Text(
                  category.label,
                  style: textTheme.labelLarge?.copyWith(
                    color: category == chosen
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

/// The chosen link, with a small tag saying which list it came from.
class _LinkLabel extends StatelessWidget {
  const _LinkLabel({
    required this.name,
    required this.tag,
    required this.colors,
  });

  final String name;

  /// "Fields", "Crops" or "Animals", or null for a general entry.
  final String? tag;

  final AppColorSet colors;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final String? tagText = tag;

    return Row(
      children: <Widget>[
        Expanded(child: Text(name, style: textTheme.bodyLarge)),
        if (tagText != null)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: colors.secondarySoft,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              tagText,
              style: textTheme.labelSmall?.copyWith(
                color: colors.onSecondarySoft,
              ),
            ),
          ),
      ],
    );
  }
}

class _Label extends StatelessWidget {
  const _Label({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 0, 0, 8),
      child: Text(text, style: Theme.of(context).textTheme.titleSmall),
    );
  }
}

class _ErrorLine extends StatelessWidget {
  const _ErrorLine({required this.testId, required this.message});

  final String testId;
  final String? message;

  @override
  Widget build(BuildContext context) {
    final String? text = message;
    if (text == null) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 6, 0, 0),
      child: TestId(
        testId,
        child: Text(
          text,
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: context.colors.error),
        ),
      ),
    );
  }
}
