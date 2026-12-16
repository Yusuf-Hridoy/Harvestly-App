/// Whether money came in or went out.
enum MoneyKind {
  income('Income'),
  expense('Expense');

  const MoneyKind(this.label);

  /// The word shown on the switch at the top of the form.
  final String label;

  /// The kind saved under this name, or Income when the name is unknown.
  static MoneyKind fromName(String? name) {
    for (final MoneyKind kind in MoneyKind.values) {
      if (kind.name == name) return kind;
    }
    return MoneyKind.income;
  }
}

/// What an entry was for.
///
/// Each category belongs to one kind, so the form only shows the chips that
/// fit the Income or Expense side the user picked. Both sides have an
/// "Other", so the two carry different names in storage and in test IDs.
enum MoneyCategory {
  eggs('Eggs', MoneyKind.income, 'Sold eggs'),
  milk('Milk', MoneyKind.income, 'Sold milk'),
  crops('Crops', MoneyKind.income, 'Sold crops'),
  animals('Animals', MoneyKind.income, 'Sold animals'),
  otherIncome('Other', MoneyKind.income, 'Other income'),
  feed('Feed', MoneyKind.expense, 'Feed'),
  seeds('Seeds', MoneyKind.expense, 'Seeds'),
  medicine('Medicine', MoneyKind.expense, 'Medicine'),
  tools('Tools', MoneyKind.expense, 'Tools'),
  labour('Labour', MoneyKind.expense, 'Labour'),
  otherExpense('Other', MoneyKind.expense, 'Other');

  const MoneyCategory(this.label, this.kind, this.rowTitle);

  /// The chip text, for example "Feed".
  final String label;

  /// The side of the form this category belongs to.
  final MoneyKind kind;

  /// The title of an entry row, for example "Sold eggs".
  final String rowTitle;

  /// The part that goes into this category's test ID, for example
  /// `eggs` in `money_form_category_eggs_chip`.
  String get idPart => switch (this) {
    MoneyCategory.otherIncome => 'other_income',
    MoneyCategory.otherExpense => 'other_expense',
    _ => label.toLowerCase(),
  };

  /// The hint in the Quantity box for this category, for example "120 eggs"
  /// for eggs and "10 litres" for milk. It is only an example, so the two
  /// "Other" categories, which could be anything, have none.
  String? get quantityHint => switch (this) {
    MoneyCategory.eggs => '120 eggs',
    MoneyCategory.milk => '10 litres',
    MoneyCategory.crops => '25 kg',
    MoneyCategory.animals => '2 goats',
    MoneyCategory.feed => '3 bags',
    MoneyCategory.seeds => '1 kg',
    MoneyCategory.medicine => '2 bottles',
    MoneyCategory.tools => '1 piece',
    MoneyCategory.labour => '3 days',
    MoneyCategory.otherIncome || MoneyCategory.otherExpense => null,
  };

  /// Every category on one side of the form, in the order they are shown.
  static List<MoneyCategory> forKind(MoneyKind kind) => MoneyCategory.values
      .where((MoneyCategory category) => category.kind == kind)
      .toList();

  /// The category saved under this name, or null when the name is unknown.
  static MoneyCategory? fromName(String? name) {
    for (final MoneyCategory category in MoneyCategory.values) {
      if (category.name == name) return category;
    }
    return null;
  }
}

/// What a money entry can be linked to.
///
/// Tasks link to a field or a group. Money also links to one crop, because
/// a sale is usually of one crop rather than of the whole field.
enum MoneyLinkKind {
  field('Fields'),
  crop('Crops'),
  group('Animals');

  const MoneyLinkKind(this.tag);

  /// The heading the link picker puts this kind under.
  final String tag;

  /// The kind saved under this name, or Fields when the name is unknown.
  static MoneyLinkKind fromName(String? name) {
    for (final MoneyLinkKind kind in MoneyLinkKind.values) {
      if (kind.name == name) return kind;
    }
    return MoneyLinkKind.field;
  }
}

/// The field, crop or animal group a money entry belongs to.
class MoneyLink {
  const MoneyLink({required this.kind, required this.id, this.fieldId});

  /// A link to one field.
  const MoneyLink.field(String fieldId)
    : kind = MoneyLinkKind.field,
      id = fieldId,
      fieldId = null;

  /// A link to one crop, which also needs the field it grows in.
  const MoneyLink.crop({required String fieldId, required String cropId})
    : kind = MoneyLinkKind.crop,
      id = cropId,
      // ignore: prefer_initializing_formals
      fieldId = fieldId;

  /// A link to one animal group.
  const MoneyLink.group(String groupId)
    : kind = MoneyLinkKind.group,
      id = groupId,
      fieldId = null;

  factory MoneyLink.fromJson(Map<String, dynamic> json) => MoneyLink(
    kind: MoneyLinkKind.fromName(json['kind'] as String?),
    id: json['id'] as String,
    fieldId: json['fieldId'] as String?,
  );

  final MoneyLinkKind kind;

  /// The field id, crop id or animal group id.
  final String id;

  /// For a crop, the field it grows in. Null for the other kinds.
  final String? fieldId;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'kind': kind.name,
    'id': id,
    if (fieldId != null) 'fieldId': fieldId,
  };

  @override
  bool operator ==(Object other) =>
      other is MoneyLink &&
      other.kind == kind &&
      other.id == id &&
      other.fieldId == fieldId;

  @override
  int get hashCode => Object.hash(kind, id, fieldId);
}

/// One sale or one cost.
class MoneyEntry {
  const MoneyEntry({
    required this.id,
    required this.kind,
    required this.category,
    required this.amount,
    required this.date,
    this.quantity = '',
    this.link,
    this.note = '',
    required this.createdAt,
  });

  factory MoneyEntry.fromJson(Map<String, dynamic> json) {
    final MoneyKind kind = MoneyKind.fromName(json['kind'] as String?);
    final MoneyCategory category =
        MoneyCategory.fromName(json['category'] as String?) ??
        (kind == MoneyKind.income
            ? MoneyCategory.otherIncome
            : MoneyCategory.otherExpense);
    return MoneyEntry(
      id: json['id'] as String,
      kind: kind,
      category: category,
      amount: (json['amount'] as num?)?.toInt() ?? 0,
      date: DateTime.parse(json['date'] as String),
      quantity: json['quantity'] as String? ?? '',
      link: json['link'] == null
          ? null
          : MoneyLink.fromJson(json['link'] as Map<String, dynamic>),
      note: json['note'] as String? ?? '',
      createdAt: DateTime.parse(json['createdAt'] as String),
    );
  }

  final String id;
  final MoneyKind kind;
  final MoneyCategory category;

  /// Whole Taka. Harvestly has no paisa.
  final int amount;

  /// The day the money moved, with no time of day.
  final DateTime date;

  /// Shown exactly as the user typed it, for example "120 eggs". Empty when
  /// they left it out.
  final String quantity;

  /// What the entry belongs to, or null for a general one.
  final MoneyLink? link;

  /// A short note, up to 120 characters. Empty when there is none.
  final String note;

  /// When the entry was added, which orders entries dated the same day.
  final DateTime createdAt;

  bool get isIncome => kind == MoneyKind.income;

  MoneyEntry copyWith({
    MoneyKind? kind,
    MoneyCategory? category,
    int? amount,
    DateTime? date,
    String? quantity,
    MoneyLink? link,
    bool clearLink = false,
    String? note,
  }) => MoneyEntry(
    id: id,
    kind: kind ?? this.kind,
    category: category ?? this.category,
    amount: amount ?? this.amount,
    date: date ?? this.date,
    quantity: quantity ?? this.quantity,
    link: clearLink ? null : (link ?? this.link),
    note: note ?? this.note,
    createdAt: createdAt,
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'kind': kind.name,
    'category': category.name,
    'amount': amount,
    'date': date.toIso8601String(),
    'quantity': quantity,
    if (link != null) 'link': link!.toJson(),
    'note': note,
    'createdAt': createdAt.toIso8601String(),
  };
}
