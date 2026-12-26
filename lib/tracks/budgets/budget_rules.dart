// قواعد الميزانيات والأهداف: كل رقم هنا بيتحسب من معاملات المستخدم نفسه.
//
// أربع قواعد مقصودة:
//  ١. مفيش رقم بيتحسب مرتين: المصروف والدخل بييجوا من lib/spending.dart نفسه
//     اللي التحليلات بتقرا منه، فشاشة الميزانية وشاشة التحليلات مستحيل يقولوا
//     رقمين لنفس الحاجة.
//  ٢. اللي مش معروف بيتقال، مش بيتخمّن: تصنيف من غير تاريخ مايقولش رقم؛
//     الشهور الناقصة مايتقترحش منها حد؛ والدخل صفر مايطلعش نسبة ادخار.
//  ٣. الاقتراح اقتراح: الدوال هنا بترجّع قيمة مقترحة وسببها، والحفظ بيحصل
//     بضغطة من المستخدم بعد ما يشوفها ويعدّلها.
//  ٤. كل مبلغ بيتنسّق بـ formatMoney، ومفيش جمع أو طرح بيتكتب بإيد في الشاشة.
library;

import '../../analytics_range.dart';
import '../../categories.dart';
import '../../instalments.dart' show kArabicMonths;
import '../../merchant_alias.dart';
import '../../money_format.dart';
import '../../piastres.dart';
import '../../spending.dart';

// ---------------------------------------------------------------------------
// الشهور والتواريخ
// ---------------------------------------------------------------------------

/// أول لحظة في شهر [month].
DateTime monthStart(DateTime month) => DateTime(month.year, month.month, 1);

/// أول لحظة في الشهر اللي بعد [month].
DateTime monthAfter(DateTime month) => DateTime(month.year, month.month + 1, 1);

/// عدد أيام الشهر اللي فيه [month].
int daysInMonth(DateTime month) => DateTime(month.year, month.month + 1, 0).day;

/// مفتاح الشهر زي `2026-12`، بيتخزن في جدول التنبيهات عشان التنبيه ما يتكررش
/// في نفس الشهر.
String monthKey(DateTime month) =>
    '${month.year}-${month.month.toString().padLeft(2, '0')}';

/// اسم الشهر بالعربي وبالسنة: `ديسمبر 2026`.
String monthLabel(DateTime month) =>
    '${kArabicMonths[month.month - 1]} ${month.year}';

/// التاريخ المختصر: `15 ديسمبر`.
String shortDate(DateTime date) =>
    '${date.day} ${kArabicMonths[date.month - 1]}';

/// التاريخ الكامل: `15 ديسمبر 2026`.
String longDate(DateTime date) =>
    '${date.day} ${kArabicMonths[date.month - 1]} ${date.year}';

// ---------------------------------------------------------------------------
// ٢٠. أساسي مقابل كمالي
// ---------------------------------------------------------------------------

/// أولوية الصرف: أساسي (مصروف مابيتشالش) أو كمالي (مصروف ممكن يتقلل).
enum SpendingPriority {
  essential('أساسي'),
  luxury('كمالي');

  const SpendingPriority(this.labelAr);

  /// الاسم اللي بيظهر على الشاشة.
  final String labelAr;
}

/// التصنيفات اللي بتتحسب كمالي من غير ما المستخدم يعمل حاجة.
///
/// القاعدة: أي تصنيف مش في القايمة دي بيتحسب أساسي. الاختيار ده مقصود —
/// الكمالي رقم بيقول للمستخدم «ده اللي تقدر تقلله»، ولو دخّلنا فيه تصنيف
/// مش متأكدين منه (زي «أخرى» أو «تحويل») الرقم يبقى أكبر من الحقيقة والنصيحة
/// تبقى غلط. الناقص بيظهر في الشاشة، والمستخدم بيغيّره بضغطة.
const Map<String, SpendingPriority> kDefaultPriorities =
    <String, SpendingPriority>{
      'restaurants': SpendingPriority.luxury,
      'coffee': SpendingPriority.luxury,
      'shopping': SpendingPriority.luxury,
      'clothing': SpendingPriority.luxury,
      'furniture': SpendingPriority.luxury,
      'electronics': SpendingPriority.luxury,
      'entertainment': SpendingPriority.luxury,
      'travel': SpendingPriority.luxury,
      'personal_care': SpendingPriority.luxury,
      'sports': SpendingPriority.luxury,
      'gifts': SpendingPriority.luxury,
      'subscriptions': SpendingPriority.luxury,
      'home_help': SpendingPriority.luxury,
    };

/// أولوية تصنيف: اختيار المستخدم الأول، وبعده الافتراضي، وأي حاجة تانية أساسي.
SpendingPriority priorityOf(
  String categoryId, [
  Map<String, SpendingPriority> overrides = const <String, SpendingPriority>{},
]) =>
    overrides[categoryId] ??
    kDefaultPriorities[categoryId] ??
    SpendingPriority.essential;

/// تقسيم مصروف الفترة بين أساسي وكمالي.
class PrioritySplit {
  const PrioritySplit({
    required this.essential,
    required this.luxury,
    required this.rows,
  });

  const PrioritySplit.empty()
    : essential = 0,
      luxury = 0,
      rows = const <PrioritySpendRow>[];

  final double essential;
  final double luxury;

  /// مصروف كل تصنيف في الفترة، عشان الشاشة تقدر تقول الرقم جاي منين.
  final List<PrioritySpendRow> rows;

  double get total => essential + luxury;

  /// المصروف بالقروش، عشان الجمع والمقارنة ما يعدّوش على كسر عشري.
  int get essentialPiastres => piastresFromPounds(essential);
  int get luxuryPiastres => piastresFromPounds(luxury);

  /// نسبة الكمالي من المصروف، بالنص المئوي من غير تقريب (الشاشة بتقرّب).
  /// دي نسبة مش مبلغ، فبتفضل كسر عادي.
  double get luxuryShare {
    final int totalPiastres = essentialPiastres + luxuryPiastres;
    return totalPiastres <= 0 ? 0 : luxuryPiastres / totalPiastres;
  }

  /// «كنت هتوفّر كام لو قلّلت الكمالي للنص» — نص الكمالي بالقروش، من غير أي
  /// رقم جديد. النص بيتقرّب لقرش واحد لما الكمالي عدد فردي من القروش.
  double get halfLuxurySaving =>
      poundsFromPiastres((luxuryPiastres / 2).round());
}

/// صف واحد في تقسيم الأولوية: تصنيف ومصروفه وأولويته.
class PrioritySpendRow {
  const PrioritySpendRow({
    required this.category,
    required this.priority,
    required this.spent,
  });

  final AppCategory category;
  final SpendingPriority priority;
  final double spent;
}

/// تقسيم مصروف [transactions] في الفترة [range].
///
/// الحركات المحايدة (تحويل بين حساباتك) مش مصروف أصلًا، فمابتظهرش هنا:
/// مصدرها [spendingTransactionsIn] نفسه اللي التحليلات بتستعمله.
PrioritySplit prioritySplit(
  List<Map<String, dynamic>> transactions, {
  required DateTime now,
  Map<String, SpendingPriority> overrides = const <String, SpendingPriority>{},
}) {
  final Map<String, int> byCategory = <String, int>{};
  for (final Map<String, dynamic> tx in spendingTransactionsIn(
    transactions,
    monthDateRange(now),
  )) {
    final String id = categoryFor(tx['category']?.toString()).id;
    byCategory[id] = (byCategory[id] ?? 0) + rowPoundsToPiastres(tx['amount']);
  }
  int essential = 0;
  int luxury = 0;
  final List<PrioritySpendRow> rows = <PrioritySpendRow>[];
  for (final MapEntry<String, int> entry in byCategory.entries) {
    if (entry.value <= 0) continue;
    final AppCategory category = categoryById(entry.key);
    final SpendingPriority priority = priorityOf(category.id, overrides);
    if (priority == SpendingPriority.luxury) {
      luxury += entry.value;
    } else {
      essential += entry.value;
    }
    rows.add(
      PrioritySpendRow(
        category: category,
        priority: priority,
        spent: poundsFromPiastres(entry.value),
      ),
    );
  }
  rows.sort(
    (PrioritySpendRow a, PrioritySpendRow b) => b.spent.compareTo(a.spent),
  );
  return PrioritySplit(
    essential: poundsFromPiastres(essential),
    luxury: poundsFromPiastres(luxury),
    rows: rows,
  );
}

/// آخر عمليات الكماليات في الشهر، الأحدث الأول.
///
/// الشاشة بتعرضها كدليل على رقم الكمالي: «العملية دي من الكماليات» بنفس
/// الوسم اللي بيتحط على المعاملة.
List<Map<String, dynamic>> luxuryTransactions(
  List<Map<String, dynamic>> transactions, {
  required DateTime now,
  Map<String, SpendingPriority> overrides = const <String, SpendingPriority>{},
  int limit = 5,
}) {
  final List<Map<String, dynamic>> rows =
      spendingTransactionsIn(transactions, monthDateRange(now))
          .where(
            (Map<String, dynamic> tx) =>
                priorityOf(
                  categoryFor(tx['category']?.toString()).id,
                  overrides,
                ) ==
                SpendingPriority.luxury,
          )
          .toList();
  rows.sort((Map<String, dynamic> a, Map<String, dynamic> b) {
    final DateTime? da = _whenOf(a);
    final DateTime? db = _whenOf(b);
    if (da == null || db == null) return 0;
    return db.compareTo(da);
  });
  return rows.take(limit).toList();
}

/// أولوية معاملة واحدة، للوسم اللي على بطاقة المعاملة.
SpendingPriority priorityForTransaction(
  Map<String, dynamic> tx, [
  Map<String, SpendingPriority> overrides = const <String, SpendingPriority>{},
]) => priorityOf(categoryFor(tx['category']?.toString()).id, overrides);

DateTime? _whenOf(Map<String, dynamic> tx) {
  final Object? raw = tx['received_at'] ?? tx['created_at'];
  if (raw == null) return null;
  return DateTime.tryParse(raw.toString());
}

// ---------------------------------------------------------------------------
// ١٩. ميزانية الفئة الفرعية
// ---------------------------------------------------------------------------

/// حد محفوظ لتصنيف واحد، من جدول `category_budgets` اللي الميزانيات بتقرا منه.
class BudgetLimit {
  const BudgetLimit({required this.categoryId, required this.monthlyLimit});

  final String categoryId;
  final double monthlyLimit;
}

/// سطر في شجرة الميزانية: تصنيف، وحده، ومصروفه، وفروعه.
///
/// المعنى المقصود: حد الفئة الأم بيغطي الفئة الأم وفروعها مع بعض (الرقم
/// الكبير اللي المستخدم شايفه فوق)، وحد الفئة الفرعية سقف أضيق جواها.
/// السطر بيعرض الاتنين من غير ما يجمعهم في رقم واحد يخبّي أحدهما.
class BudgetRow {
  const BudgetRow({
    required this.category,
    required this.limit,
    required this.spentOwn,
    this.children = const <BudgetRow>[],
  });

  final AppCategory category;

  /// الحد المحفوظ للتصنيف نفسه. صفر = مفيش حد (بس ممكن يكون ليه فروع بحدود).
  final double limit;

  /// مصروف التصنيف نفسه، من غير فروعه.
  final double spentOwn;

  final List<BudgetRow> children;

  /// الحد الشامل بالقروش: حد التصنيف لو موجود، وإلا مجموع حدود الفروع.
  int get effectiveLimitPiastres {
    if (limit > 0) return piastresFromPounds(limit);
    int sum = 0;
    for (final BudgetRow child in children) {
      sum += piastresFromPounds(child.limit);
    }
    return sum;
  }

  /// المصروف الشامل بالقروش: التصنيف نفسه + فروعه.
  int get spentTotalPiastres {
    int sum = piastresFromPounds(spentOwn);
    for (final BudgetRow child in children) {
      sum += piastresFromPounds(child.spentOwn);
    }
    return sum;
  }

  /// الحد الشامل بالجنيه، للعرض.
  double get effectiveLimit => poundsFromPiastres(effectiveLimitPiastres);

  /// المصروف الشامل بالجنيه، للعرض.
  double get spentTotal => poundsFromPiastres(spentTotalPiastres);

  /// الحد الشامل بيغطي الفروع، فالمقارنة بتحصل بالقروش على المصروف الشامل.
  double get remaining => poundsFromPiastres(remainingPiastres);

  int get remainingPiastres => effectiveLimitPiastres - spentTotalPiastres;

  bool get over => effectiveLimitPiastres > 0 && remainingPiastres < 0;

  /// نسبة الاستهلاك للسطر الملون، مقصوصة عند 1 عشان الشريط ما يطلعش بره.
  /// نسبة مش مبلغ، فبتتحسب من القروش بكسر عادي.
  double get ratio => effectiveLimitPiastres <= 0
      ? 0
      : (spentTotalPiastres / effectiveLimitPiastres).clamp(0.0, 1.0);

  /// فروع ليه حد أو مصروف. الفروع الفاضية مش بتزحم الشاشة.
  bool get hasChildren => children.isNotEmpty;
}

/// صفوف الشهر اللي مالهاش تصنيف خالص (عمود التصنيف فاضي).
///
/// الصف ده مابيتحسبش في أي ميزانية، ولا بيتحط في «أخرى»: ربطه بتصنيف تخمين
/// بيغيّر رقم فلوس، والمستخدم ماقالش إنه تبع التصنيف ده. الشاشة بتقول عدده
/// بدل ما تسكت عنه، عشان الفلوس اللي بره أي ميزانية تبان.
List<Map<String, dynamic>> uncategorizedRows(
  List<Map<String, dynamic>> transactions, {
  required DateTime now,
}) => spendingTransactionsIn(transactions, monthDateRange(now))
    .where(
      (Map<String, dynamic> tx) =>
          (tx['category'] ?? '').toString().trim().isEmpty,
    )
    .toList();

/// مصروف الشهر لكل تصنيف، من غير الصفوف اللي مالهاش تصنيف.
///
/// نفس مصدر التحليلات ([spendingTransactionsIn])، فالفرق الوحيد عن
/// `spendingByCategoryIn` إن الصف الفاضي بيتشال بدل ما يروح لـ«أخرى».
Map<String, double> budgetSpendingByCategory(
  List<Map<String, dynamic>> transactions, {
  required DateTime now,
}) {
  final Map<String, int> totals = <String, int>{};
  for (final Map<String, dynamic> tx in spendingTransactionsIn(
    transactions,
    monthDateRange(now),
  )) {
    if ((tx['category'] ?? '').toString().trim().isEmpty) continue;
    final String id = categoryFor(tx['category']?.toString()).id;
    totals[id] = (totals[id] ?? 0) + rowPoundsToPiastres(tx['amount']);
  }
  return totals.map(
    (String id, int total) => MapEntry(id, poundsFromPiastres(total)),
  );
}

/// شجرة الميزانية للشهر اللي فيه [now].
///
/// التصنيف بيظهر كسطر جذري لو: ليه حد، أو عليه مصروف الشهر ده، أو ليه فرع
/// بيستاهل يظهر. الفرع بيظهر لو ليه حد أو عليه مصروف — مش كل الـ46 تصنيف
/// بتطلع على الشاشة كل شهر.
List<BudgetRow> budgetRows(
  List<BudgetLimit> limits,
  List<Map<String, dynamic>> transactions, {
  required DateTime now,
}) {
  final Map<String, double> limitsById = <String, double>{
    for (final BudgetLimit limit in limits)
      if (limit.monthlyLimit > 0) limit.categoryId: limit.monthlyLimit,
  };
  final Map<String, double> spent = budgetSpendingByCategory(
    transactions,
    now: now,
  );

  bool shows(String id) => limitsById.containsKey(id) || (spent[id] ?? 0) > 0;

  final List<BudgetRow> roots = <BudgetRow>[];
  for (final AppCategory category in kAllCategories) {
    if (category.kind != CategoryKind.expense) continue;
    if (category.parent != null) continue;
    final List<BudgetRow> children = <BudgetRow>[
      for (final AppCategory child in kAllCategories)
        if (child.kind == CategoryKind.expense && child.parent == category.id)
          if (shows(child.id))
            BudgetRow(
              category: child,
              limit: limitsById[child.id] ?? 0,
              spentOwn: spent[child.id] ?? 0,
            ),
    ];
    if (!shows(category.id) && children.isEmpty) continue;
    roots.add(
      BudgetRow(
        category: category,
        limit: limitsById[category.id] ?? 0,
        spentOwn: spent[category.id] ?? 0,
        children: children,
      ),
    );
  }
  roots.sort(_byRisk);
  return roots;
}

/// حصيلة الحدود: كام تصنيف عليه حد، وكام منهم لسه جوّه الحد.
///
/// السطر الأم بيتحسب على مصروفه الشامل (هو وفروعه) زي التنبيهات، عشان
/// الرقم اللي في التحليلات يكون نفس اللي الشاشة بتقوله.
class BudgetHealth {
  const BudgetHealth({required this.budgeted, required this.within});

  /// عدد التصنيفات اللي عليها حد.
  final int budgeted;

  /// منهم اللي لسه جوّه الحد.
  final int within;

  int get over => budgeted - within;
}

BudgetHealth budgetHealth(
  List<BudgetLimit> limits,
  List<Map<String, dynamic>> transactions, {
  required DateTime now,
}) {
  int budgeted = 0;
  int within = 0;
  void walk(List<BudgetRow> rows) {
    for (final BudgetRow row in rows) {
      if (row.limit > 0) {
        budgeted++;
        if (!row.over) within++;
      }
      walk(row.children);
    }
  }

  walk(budgetRows(limits, transactions, now: now));
  return BudgetHealth(budgeted: budgeted, within: within);
}

/// ترتيب الأسطر: اللي عدّى حدّه الأول، وبعده الأقرب للحد.
int _byRisk(BudgetRow a, BudgetRow b) {
  if (a.over != b.over) return a.over ? -1 : 1;
  return b.ratio.compareTo(a.ratio);
}

/// كل السطور اللي عليها حد فعلي (الأم والفروع)، للتنبيهات.
///
/// التنبيه على السطر الأم بيتحسب على المصروف الشامل، مش على مصروفه لوحده:
/// «أكل» عدّى حده لما مطاعمه وقهوته يعدّوا معاه.
List<BudgetRow> limitedRows(List<BudgetRow> roots) {
  final List<BudgetRow> out = <BudgetRow>[];
  for (final BudgetRow root in roots) {
    if (root.effectiveLimit > 0) out.add(root);
  }
  return out;
}

// ---------------------------------------------------------------------------
// ٢٢. اقتراح حدود من بيانات المستخدم
// ---------------------------------------------------------------------------

/// شهر بيحسب في الاقتراح: كامل، وفيه بيانات، والتطبيق كان بيسجّل قبله.
class CompleteMonth {
  const CompleteMonth({
    required this.month,
    required this.spendingCount,
    required this.total,
  });

  final DateTime month;
  final int spendingCount;
  final double total;
}

/// اقتراح حد لتصنيف واحد، أو سبب إن مفيش اقتراح.
class BudgetSuggestion {
  const BudgetSuggestion({
    required this.categoryId,
    required this.average,
    required this.monthsUsed,
    this.suggested,
    this.reason,
  });

  final String categoryId;

  /// متوسط المصروف الشهري في الشهور اللي حسبناها.
  final double average;

  /// عدد الشهور اللي دخلت الحساب.
  final int monthsUsed;

  /// الحد المقترح، أو null لما مفيش اقتراح (وساعتها [reason] مش فاضي).
  final double? suggested;

  final String? reason;

  bool get hasSuggestion => suggested != null;
}

/// نتيجة الاقتراح كلها: الشهور اللي حسبناها، والسبب العام لو مفيش اقتراح.
class SuggestionSet {
  const SuggestionSet({
    required this.months,
    required this.rows,
    this.blockedReason,
  });

  final List<CompleteMonth> months;
  final List<BudgetSuggestion> rows;

  /// مش فاضي لما الشهور الكاملة مش كفاية، وبيتقال للمستخدم بالنص.
  final String? blockedReason;

  bool get hasAny => rows.any((BudgetSuggestion r) => r.hasSuggestion);
}

/// أقرب رقم فوق [value] من مضاعفات [step] (افتراضي 50).
///
/// التقريب فوق مش تحت: حد مقترح أقل من المصروف الحقيقي بيخلي المستخدم يعدّي
/// حده من أول أسبوع، وده أسوأ من حد أعلى بـ50 جنيه.
double roundUpTo(double value, [double step = 50]) {
  if (value <= 0) return 0;
  final double steps = (value / step).ceilToDouble();
  return steps * step;
}

/// الشهور الكاملة اللي الاقتراح بيتحسب عليها.
///
/// الشهر الكامل: قبل الشهر الحالي، فيه مصروف واحد على الأقل، وأول معاملة
/// في التطبيق قبل أول الشهر ده (يعني التطبيق كان شغال من أوله). الشهر اللي
/// التطبيق اشتغل في نصه مش كامل: مصروفه ناقص، والاقتراح منه بيطلع أقل من
/// الحقيقة.
List<CompleteMonth> completeMonths(
  List<Map<String, dynamic>> transactions, {
  required DateTime now,
  int maxMonths = 3,
}) {
  DateTime? first;
  for (final Map<String, dynamic> tx in transactions) {
    final DateTime? when = _whenOf(tx);
    if (when == null) continue;
    if (first == null || when.isBefore(first)) first = when;
  }
  if (first == null) return const <CompleteMonth>[];
  final List<CompleteMonth> out = <CompleteMonth>[];
  DateTime cursor = monthStart(DateTime(now.year, now.month - 1, 1));
  while (out.length < maxMonths) {
    if (!first.isBefore(cursor)) break;
    final DateRange range = DateRange(cursor, monthAfter(cursor));
    final List<Map<String, dynamic>> rows = spendingTransactionsIn(
      transactions,
      range,
    );
    if (rows.isNotEmpty) {
      int total = 0;
      for (final Map<String, dynamic> tx in rows) {
        total += rowPoundsToPiastres(tx['amount']);
      }
      out.add(
        CompleteMonth(
          month: cursor,
          spendingCount: rows.length,
          total: poundsFromPiastres(total),
        ),
      );
    }
    cursor = DateTime(cursor.year, cursor.month - 1, 1);
  }
  return out;
}

/// اقتراح حد لكل تصنيف من الشهور الكاملة.
///
/// [minMonths] أقل عدد شهور كاملة يسمح بالاقتراح. أقل من كده مفيش اقتراح
/// خالص، والسبب بيتقال بالنص بدل ما رقم يطلع من شهر واحد ويبقى تخمين.
SuggestionSet suggestBudgetLimits(
  List<Map<String, dynamic>> transactions, {
  required DateTime now,
  int maxMonths = 3,
  int minMonths = 2,
}) {
  final List<CompleteMonth> months = completeMonths(
    transactions,
    now: now,
    maxMonths: maxMonths,
  );
  if (months.length < minMonths) {
    final String have = months.isEmpty
        ? 'مفيش ولا شهر كامل'
        : 'عندنا ${months.length} ${months.length == 1 ? 'شهر كامل' : 'شهور كاملة'} بس';
    return SuggestionSet(
      months: months,
      rows: const <BudgetSuggestion>[],
      blockedReason:
          '$have من $maxMonths. الاقتراح محتاج $minMonths على الأقل، '
          'عشان الرقم ما يطلعش من شهر واحد ناقص.',
    );
  }
  final Map<String, int> totals = <String, int>{};
  for (final CompleteMonth month in months) {
    for (final Map<String, dynamic> tx in spendingTransactionsIn(
      transactions,
      DateRange(month.month, monthAfter(month.month)),
    )) {
      final String id = categoryFor(tx['category']?.toString()).id;
      totals[id] = (totals[id] ?? 0) + rowPoundsToPiastres(tx['amount']);
    }
  }
  final List<BudgetSuggestion> rows = <BudgetSuggestion>[];
  for (final AppCategory category in kAllCategories) {
    if (category.kind != CategoryKind.expense) continue;
    final int? total = totals[category.id];
    if (total == null || total <= 0) continue;
    // المتوسط نسبة مش مبلغ مخزّن: إجمالي القروش ÷ عدد الشهور.
    final double average = total / months.length / 100;
    if (average < 50) {
      rows.add(
        BudgetSuggestion(
          categoryId: category.id,
          average: average,
          monthsUsed: months.length,
          reason:
              'متوسطه ${formatMoney(average, withCurrency: false)} ج.م في الشهر، '
              'أقل من إنه يبقى حد.',
        ),
      );
      continue;
    }
    final double suggested = roundUpTo(average);
    rows.add(
      BudgetSuggestion(
        categoryId: category.id,
        average: average,
        monthsUsed: months.length,
        suggested: suggested,
        reason:
            'متوسط ${formatMoney(average, withCurrency: false)} ج.م على '
            '${months.length} ${months.length == 1 ? 'شهر' : 'شهور'} كاملة، '
            'والتقريب فوق لأقرب 50.',
      ),
    );
  }
  rows.sort(
    (BudgetSuggestion a, BudgetSuggestion b) =>
        (b.suggested ?? b.average).compareTo(a.suggested ?? a.average),
  );
  return SuggestionSet(months: months, rows: rows);
}

// ---------------------------------------------------------------------------
// ١٩ب. إسناد الفئة الفرعية تلقائيًا
// ---------------------------------------------------------------------------

/// قاعدة اتعلمناها من المستخدم: المتجر ده بيتصنّف تحت التصنيف الفرعي ده.
///
/// نفس فكرة `lib/merchant_rules.dart`: القاعدة بتتولد من اختياره هو، مش من
/// تخمين، وكل صف بيتحط بقاعدة بيقول السبب.
class SubcategoryRule {
  const SubcategoryRule({
    required this.merchantKey,
    required this.categoryId,
    required this.createdAt,
  });

  final String merchantKey;
  final String categoryId;
  final DateTime? createdAt;
}

/// اقتراح إسناد لصف واحد: المعاملة، والتصنيف الفرعي، والسبب بالنص.
class SubcategorySuggestion {
  const SubcategorySuggestion({
    required this.transactionId,
    required this.merchantKey,
    required this.categoryId,
    required this.reason,
  });

  final int transactionId;
  final String merchantKey;
  final String categoryId;
  final String reason;
}

/// مفتاح المتجر لصف: العمود `counterparty` لو موجود، وإلا العنوان.
String? merchantKeyOf(Map<String, dynamic> tx) {
  for (final Object? candidate in <Object?>[tx['counterparty'], tx['title']]) {
    final String key = merchantKey((candidate ?? '').toString());
    if (key.isNotEmpty) return key;
  }
  return null;
}

/// هل التصنيف ده فرعي (ليه أب)؟
bool isSubcategory(String categoryId) {
  final AppCategory category = categoryById(categoryId);
  return category.id == categoryId && category.parent != null;
}

/// إسناد الصفوف اللي تصنيفها فئة أم لتصنيف فرعي، من قواعد اتأكدت.
///
/// شرط الإسناد: قاعدة محفوظة للمتجر ده، أو إجماع من اختيارات المستخدم نفسه
/// (نفس المتجر اتحط تحت نفس التصنيف الفرعي في [evidenceNeeded] معاملة أو
/// أكتر). صف واحد مش إجماع، ومفيش إسناد من غيره.
///
/// القاعدة مابتدوّرش على صفوف قديمة إلا اللي لسه على الفئة الأم: أي صف
/// المستخدم ظبّطه بنفسه مابيتغيّرش.
List<SubcategorySuggestion> subcategorySuggestions(
  List<Map<String, dynamic>> transactions, {
  List<SubcategoryRule> rules = const <SubcategoryRule>[],
  int evidenceNeeded = 2,
}) {
  final Map<String, Map<String, int>> evidence = <String, Map<String, int>>{};
  for (final Map<String, dynamic> tx in transactions) {
    final String id = categoryFor(tx['category']?.toString()).id;
    if (!isSubcategory(id)) continue;
    final String? key = merchantKeyOf(tx);
    if (key == null) continue;
    final Map<String, int> counts = evidence.putIfAbsent(
      key,
      () => <String, int>{},
    );
    counts[id] = (counts[id] ?? 0) + 1;
  }
  final Map<String, String> learned = <String, String>{};
  for (final MapEntry<String, Map<String, int>> entry in evidence.entries) {
    String? best;
    int bestCount = 0;
    bool tie = false;
    for (final MapEntry<String, int> count in entry.value.entries) {
      if (count.value > bestCount) {
        best = count.key;
        bestCount = count.value;
        tie = false;
      } else if (count.value == bestCount) {
        tie = true;
      }
    }
    if (best != null && !tie && bestCount >= evidenceNeeded) {
      learned[entry.key] = best;
    }
  }
  for (final SubcategoryRule rule in rules) {
    learned[rule.merchantKey] = rule.categoryId;
  }

  final List<SubcategorySuggestion> out = <SubcategorySuggestion>[];
  for (final Map<String, dynamic> tx in transactions) {
    final int? id = (tx['id'] as num?)?.toInt();
    if (id == null) continue;
    final String current = categoryFor(tx['category']?.toString()).id;
    final AppCategory category = categoryById(current);
    if (category.id != current) continue;
    if (category.parent != null) continue; // فرعي بالفعل
    final String? key = merchantKeyOf(tx);
    if (key == null) continue;
    final String? target = learned[key];
    if (target == null) continue;
    if (!isSubcategory(target)) continue;
    final AppCategory targetCategory = categoryById(target);
    if (targetCategory.parent != category.id) continue; // مش فرع للفئة الأم دي
    out.add(
      SubcategorySuggestion(
        transactionId: id,
        merchantKey: key,
        categoryId: target,
        reason:
            '«${tx['title'] ?? key}» اتحط قبل كده تحت «${targetCategory.label}»، '
            'فالصف ده بينزل معاه.',
      ),
    );
  }
  return out;
}

// ---------------------------------------------------------------------------
// ٢١. تنبيه قبل تعدية الحد
// ---------------------------------------------------------------------------

/// نوع التنبيه: قربت من الحد، هتعدّيه بمعدلك الحالي، أو عدّيته.
enum BudgetAlertKind {
  near('قرّبت من الحد'),
  projected('هتعدّيه بمعدلك الحالي'),
  over('عدّيت الحد');

  const BudgetAlertKind(this.labelAr);

  final String labelAr;
}

/// تنبيه واحد جاهز للعرض، ومعه سبب الرقم اللي فيه.
class BudgetAlert {
  const BudgetAlert({
    required this.categoryId,
    required this.categoryLabel,
    required this.kind,
    required this.limit,
    required this.spent,
    required this.month,
    this.projectedDay,
  });

  final String categoryId;
  final String categoryLabel;
  final BudgetAlertKind kind;
  final double limit;
  final double spent;

  /// الشهر اللي التنبيه بيتكلم عنه.
  final DateTime month;

  /// اليوم اللي المعدل الحالي بيوصل فيه للحد (تنبيه [projected] بس).
  final int? projectedDay;

  /// نسبة الاستهلاك، مقصوصة عند 1.
  double get ratio => limit <= 0 ? 0 : (spent / limit).clamp(0.0, 1.0);

  /// مفتاح ثابت: تصنيف + نوع + شهر. التنبيه الواحد بيتبعت مرة في الشهر،
  /// والمفتاح هو نفسه اللي بيتخزن في جدول التنبيهات.
  String get key => '$categoryId|${kind.name}|${monthKey(month)}';
}

/// نسبة الحد اللي عندها التنبيه الأول (٨٠٪ افتراضيًا).
const double kDefaultAlertThreshold = 0.8;

/// أقل عدد أيام لازم تعدّي في الشهر قبل ما نتكلم عن المعدل.
///
/// أول يومين في الشهر المعدل بيتحسب على مصروف يوم واحد، وده بيطلع أي رقم
/// عايزه. تلات أيام أقل حاجة معقولة.
const int kMinDaysForProjection = 3;

/// التنبيهات اللي المفروض تتبعت دلوقتي، الأهم الأول.
///
/// [rows] سطور الميزانية ([limitedRows] من [budgetRows])، و[threshold] نسبة
/// التنبيه، و[now] الساعة.
///
/// الحساب:
///  • عدّى الحد: المصروف أكبر من الحد.
///  • قرّبت: المصروف بين [threshold] والحد.
///  • هتعدّيه: المصروف أقل من [threshold] بس معدل الصرف الحالي (المصروف ÷
///    الأيام اللي عدّت) بيوصل للحد قبل آخر الشهر. الرقم اللي في التنبيه هو
///    اليوم اللي بيوصل فيه، مش تخمين مبلغ.
List<BudgetAlert> planBudgetAlerts(
  List<BudgetRow> rows, {
  required DateTime now,
  double threshold = kDefaultAlertThreshold,
}) {
  final List<BudgetAlert> out = <BudgetAlert>[];
  final int days = daysInMonth(now);
  final int elapsed = now.day;
  for (final BudgetRow row in rows) {
    final double limit = row.effectiveLimit;
    if (limit <= 0) continue;
    final double spent = row.spentTotal;
    final double ratio = spent / limit;
    if (ratio >= 1) {
      out.add(
        BudgetAlert(
          categoryId: row.category.id,
          categoryLabel: row.category.label,
          kind: BudgetAlertKind.over,
          limit: limit,
          spent: spent,
          month: now,
        ),
      );
      continue;
    }
    if (ratio >= threshold) {
      out.add(
        BudgetAlert(
          categoryId: row.category.id,
          categoryLabel: row.category.label,
          kind: BudgetAlertKind.near,
          limit: limit,
          spent: spent,
          month: now,
        ),
      );
      continue;
    }
    if (elapsed < kMinDaysForProjection || spent <= 0) continue;
    final double perDay = spent / elapsed;
    if (perDay <= 0) continue;
    final int crossDay = (limit / perDay).ceil();
    if (crossDay <= days) {
      out.add(
        BudgetAlert(
          categoryId: row.category.id,
          categoryLabel: row.category.label,
          kind: BudgetAlertKind.projected,
          limit: limit,
          spent: spent,
          month: now,
          projectedDay: crossDay,
        ),
      );
    }
  }
  out.sort((BudgetAlert a, BudgetAlert b) => b.ratio.compareTo(a.ratio));
  return out;
}

/// عنوان التنبيه اللي بيظهر في شريط النظام.
String budgetAlertTitle(BudgetAlert alert) {
  switch (alert.kind) {
    case BudgetAlertKind.near:
      return 'قرّبت من حد «${alert.categoryLabel}»';
    case BudgetAlertKind.projected:
      return 'حد «${alert.categoryLabel}» في الخطر';
    case BudgetAlertKind.over:
      return 'عدّيت حد «${alert.categoryLabel}»';
  }
}

/// نص التنبيه: الرقم، ونسبته، واللي فاضل — كله من حساب واحد.
String budgetAlertBody(BudgetAlert alert, {DateTime? now}) {
  final String spent = formatMoney(alert.spent, withCurrency: false);
  final String limit = formatMoney(alert.limit, withCurrency: false);
  final int percent = (alert.ratio * 100).round();
  switch (alert.kind) {
    case BudgetAlertKind.near:
      final double left = alert.limit - alert.spent;
      return 'صرفت $spent من $limit ج.م ($percent٪). فاضل '
          '${formatMoney(left, withCurrency: false)} ج.م.';
    case BudgetAlertKind.projected:
      final String day = alert.projectedDay == null
          ? ''
          : ' يوم ${alert.projectedDay}';
      return 'بمعدل صرفك الحالي هتوصل للحد$day من الشهر. '
          'صرفت $spent من $limit ج.م لحد دلوقتي.';
    case BudgetAlertKind.over:
      final double over = alert.spent - alert.limit;
      return 'صرفت $spent من $limit ج.م. عدّيت الحد بـ'
          '${formatMoney(over, withCurrency: false)} ج.م.';
  }
}

// ---------------------------------------------------------------------------
// ٢٣ و٢٤. أهداف الادخار وصندوق الطوارئ
// ---------------------------------------------------------------------------

/// نوع الهدف: ادخار عادي، أو صندوق طوارئ (نفس الحاجة بس بيتقاس بتغطية شهور).
enum GoalKind {
  savings('هدف ادخار'),
  emergency('صندوق طوارئ');

  const GoalKind(this.labelAr);

  final String labelAr;
}

/// هدف ادخار محفوظ.
///
/// [monthlyDeposit] مبلغ الإيداع الدوري، و[depositDay] يوم الشهر اللي بيتحول
/// فيه. التطبيق مابيحوّلش فلوس: بيجدول الإيداع، وبيعرف الإيداع اللي حصل من
/// معاملات المستخدم نفسه، فالرصيد اللي بيظهر هو فلوس اتحركت فعلًا.
class SavingsGoal {
  const SavingsGoal({
    this.id,
    required this.name,
    required this.kind,
    required this.target,
    required this.monthlyDeposit,
    required this.depositDay,
    required this.createdAt,
    this.targetDate,
    this.openingBalance = 0,
    this.archived = false,
  });

  final int? id;
  final String name;
  final GoalKind kind;
  final double target;
  final double monthlyDeposit;

  /// يوم الشهر (1..28) اللي الإيداع بيحصل فيه.
  final int depositDay;

  final DateTime createdAt;

  /// الموعد اللي المستخدم عايز يوصل فيه، لو حدده.
  final DateTime? targetDate;

  /// رصيد افتتاحي كتبه المستخدم بنفسه. مش من المعاملات، وبيبان إنه كده.
  final double openingBalance;

  final bool archived;
}

/// إيداع مستحق أو اتعرف عليه.
enum DepositStatus {
  due('مستحق'),
  matched('اتعرف عليه');

  const DepositStatus(this.labelAr);

  final String labelAr;
}

/// إيداع واحد في جدول إيداعات الهدف.
class GoalDeposit {
  const GoalDeposit({
    this.id,
    required this.goalId,
    required this.dueAt,
    required this.amount,
    this.status = DepositStatus.due,
    this.matchedTransactionId,
    this.matchedAt,
    this.note,
  });

  final int? id;
  final int goalId;
  final DateTime dueAt;
  final double amount;
  final DepositStatus status;

  /// المعاملة اللي اتعرف عليها الإيداع ده.
  final int? matchedTransactionId;

  final DateTime? matchedAt;

  /// سبب الحالة بالنص (مثال: «مفيش معاملة بالمبلغ ده في الفترة»).
  final String? note;

  GoalDeposit copyWith({
    int? id,
    DepositStatus? status,
    int? matchedTransactionId,
    DateTime? matchedAt,
    String? note,
  }) => GoalDeposit(
    id: id ?? this.id,
    goalId: goalId,
    dueAt: dueAt,
    amount: amount,
    status: status ?? this.status,
    matchedTransactionId: matchedTransactionId ?? this.matchedTransactionId,
    matchedAt: matchedAt ?? this.matchedAt,
    note: note ?? this.note,
  );
}

/// مواعيد الإيداع المستحقة من أول الهدف لحد [now] (شامل).
///
/// يوم الإيداع بيتقصّر على آخر يوم في الشهر لو الشهر أقصر (31 في فبراير).
List<DateTime> depositDueDates(
  SavingsGoal goal, {
  required DateTime now,
  int maxMonths = 36,
}) {
  if (goal.monthlyDeposit <= 0) return const <DateTime>[];
  final int day = goal.depositDay.clamp(1, 28);
  final List<DateTime> out = <DateTime>[];
  DateTime cursor = monthStart(goal.createdAt);
  int guard = 0;
  while (guard < maxMonths) {
    guard++;
    final DateTime due = DateTime(
      cursor.year,
      cursor.month,
      day.clamp(1, daysInMonth(cursor)),
    );
    if (!due.isBefore(
          DateTime(
            goal.createdAt.year,
            goal.createdAt.month,
            goal.createdAt.day,
          ),
        ) &&
        !due.isAfter(now)) {
      out.add(due);
    }
    if (cursor.year == now.year && cursor.month == now.month) break;
    cursor = monthAfter(cursor);
  }
  return out;
}

/// إيداع اتعرف عليه من معاملة حقيقية.
class DepositMatch {
  const DepositMatch({
    required this.deposit,
    required this.transactionId,
    required this.amount,
    required this.date,
    required this.reason,
  });

  final GoalDeposit deposit;
  final int transactionId;
  final double amount;
  final DateTime date;
  final String reason;
}

/// بيطابق الإيداعات المستحقة مع معاملات المستخدم.
///
/// شروط المطابقة:
///  • خصم (أو تحويل بين حسابين، اللي هو مش مصروف بس فلوس اتحركت).
///  • المبلغ قريب من مبلغ الإيداع: ±1٪ أو ±5 جنيه، الأكبر فيهم.
///  • التاريخ بين يومين قبل الاستحقاق والاستحقاق اللي بعده (تحويل قبل اليوم
///    بيومين لسه تحويل الشهر ده).
///  • مش متطابق مع إيداع تاني.
///
/// لو فيه أكتر من معاملة بنفس القرب، مفيش مطابقة: «مش متأكدين» أصدق من
/// اختيار واحد منهم على المزاج. المعاملة اللي اتطابقت بتشيل علامة إنها
/// اتستخدمت، فمعاملة واحدة مابتدفعش إيداعين.
List<DepositMatch> matchDeposits({
  required List<GoalDeposit> deposits,
  required List<Map<String, dynamic>> transactions,
  DateTime? now,
  double toleranceRatio = 0.01,
  double toleranceAbs = 5,
}) {
  final DateTime clock = now ?? DateTime.now();
  final Set<int> used = <int>{
    for (final GoalDeposit deposit in deposits)
      if (deposit.matchedTransactionId != null) deposit.matchedTransactionId!,
  };
  final List<GoalDeposit> ordered = List<GoalDeposit>.of(deposits)
    ..sort((GoalDeposit a, GoalDeposit b) => a.dueAt.compareTo(b.dueAt));
  final List<DepositMatch> out = <DepositMatch>[];
  for (int i = 0; i < ordered.length; i++) {
    final GoalDeposit deposit = ordered[i];
    if (deposit.status == DepositStatus.matched) continue;
    final DateTime windowStart = deposit.dueAt.subtract(
      const Duration(days: 2),
    );
    final DateTime windowEnd = i + 1 < ordered.length
        ? ordered[i + 1].dueAt
        : DateTime(clock.year, clock.month, clock.day + 1);
    final int depositPiastres = piastresFromPounds(deposit.amount);
    final int ratioTolerance = (depositPiastres * toleranceRatio).round();
    final int absTolerance = piastresFromPounds(toleranceAbs);
    final int tolerance = ratioTolerance > absTolerance
        ? ratioTolerance
        : absTolerance;
    final List<Map<String, dynamic>> candidates = <Map<String, dynamic>>[];
    for (final Map<String, dynamic> tx in transactions) {
      final int? id = (tx['id'] as num?)?.toInt();
      if (id == null || used.contains(id)) continue;
      if (tx['type'] != 'debit') continue;
      final DateTime? when = _whenOf(tx);
      if (when == null) continue;
      if (when.isBefore(windowStart) || !when.isBefore(windowEnd)) continue;
      final int amount = rowPoundsToPiastres(tx['amount']);
      if ((amount - depositPiastres).abs() > tolerance) continue;
      candidates.add(tx);
    }
    if (candidates.isEmpty) continue;
    candidates.sort((Map<String, dynamic> a, Map<String, dynamic> b) {
      final int da = (rowPoundsToPiastres(a['amount']) - depositPiastres).abs();
      final int db = (rowPoundsToPiastres(b['amount']) - depositPiastres).abs();
      final int byAmount = da.compareTo(db);
      if (byAmount != 0) return byAmount;
      return _whenOf(a)!.compareTo(_whenOf(b)!);
    });
    if (candidates.length > 1) {
      final int first =
          (rowPoundsToPiastres(candidates[0]['amount']) - depositPiastres)
              .abs();
      final int second =
          (rowPoundsToPiastres(candidates[1]['amount']) - depositPiastres)
              .abs();
      if (first == second) continue;
    }
    final Map<String, dynamic> chosen = candidates.first;
    final int id = (chosen['id'] as num).toInt();
    final DateTime when = _whenOf(chosen)!;
    used.add(id);
    out.add(
      DepositMatch(
        deposit: deposit,
        transactionId: id,
        amount: (chosen['amount'] as num).toDouble(),
        date: when,
        reason:
            'معاملة ${formatMoney((chosen['amount'] as num).toDouble(), withCurrency: false)} '
            'ج.م يوم ${longDate(when)}',
      ),
    );
  }
  return out;
}

/// تقدّم هدف: اللي اتجمّع، واللي فاضل، والموعد المتوقع، وتغطية شهور الطوارئ.
class GoalProgress {
  const GoalProgress({
    required this.goal,
    required this.savedPiastres,
    required this.matchedCount,
    required this.dueCount,
    this.monthsToTarget,
    this.projectedDate,
    this.requiredMonthly,
    this.coverageMonths,
    this.essentialMonthlyAverage,
  });

  final SavingsGoal goal;

  /// اللي اتجمّع، بالقروش. ده الرقم اللي بيتقارن ويتجمع؛ اللي بيتعرض بالجنيه.
  final int savedPiastres;

  double get saved => poundsFromPiastres(savedPiastres);

  final int matchedCount;
  final int dueCount;

  /// كام شهر كمان بمبلغ الإيداع الحالي.
  final int? monthsToTarget;

  /// الشهر المتوقع للوصول، محسوب من مبلغ الإيداع الحالي.
  final DateTime? projectedDate;

  /// المبلغ الشهري المطلوب للوصول في [SavingsGoal.targetDate].
  final double? requiredMonthly;

  /// تغطية صندوق الطوارئ بالأشهر (الرصيد ÷ متوسط المصروف الأساسي الشهري).
  final double? coverageMonths;

  final double? essentialMonthlyAverage;

  double get target => goal.target;

  int get targetPiastres => piastresFromPounds(goal.target);

  int get remainingPiastres {
    final int left = targetPiastres - savedPiastres;
    return left > 0 ? left : 0;
  }

  double get remaining => poundsFromPiastres(remainingPiastres);

  double get ratio => targetPiastres <= 0
      ? 0
      : (savedPiastres / targetPiastres).clamp(0.0, 1.0);

  bool get reached => targetPiastres > 0 && savedPiastres >= targetPiastres;
}

/// تقدّم هدف واحد من إيداعاته.
///
/// [essentialMonthlyAverage] متوسط المصروف الأساسي الشهري، ومحتاجه صندوق
/// الطوارئ بس؛ لو مش موجود، التغطية بتفضل null والشاشة بتقول إن التاريخ مش
/// كفاية بدل ما تقسم على صفر.
GoalProgress goalProgress(
  SavingsGoal goal,
  List<GoalDeposit> deposits, {
  required DateTime now,
  double? essentialMonthlyAverage,
}) {
  int savedPiastres = piastresFromPounds(goal.openingBalance);
  int matched = 0;
  int due = 0;
  for (final GoalDeposit deposit in deposits) {
    if (deposit.goalId != (goal.id ?? -1)) continue;
    if (deposit.status == DepositStatus.matched) {
      savedPiastres += piastresFromPounds(deposit.amount);
      matched++;
    } else {
      due++;
    }
  }
  final int targetPiastres = piastresFromPounds(goal.target);
  int? months;
  DateTime? projected;
  final int depositPiastres = piastresFromPounds(goal.monthlyDeposit);
  if (depositPiastres > 0) {
    final int left = targetPiastres - savedPiastres;
    if (left <= 0) {
      months = 0;
      projected = now;
    } else {
      // عدد الشهور نسبة بين مبلغين، والطرفين قروش.
      months = (left / depositPiastres).ceil();
      projected = DateTime(now.year, now.month + months, 1);
    }
  }
  double? required;
  if (goal.targetDate != null) {
    final DateTime target = goal.targetDate!;
    int monthsLeft = (target.year - now.year) * 12 + (target.month - now.month);
    if (monthsLeft <= 0) monthsLeft = 1;
    final int left = targetPiastres - savedPiastres;
    required = left <= 0 ? 0 : poundsFromPiastres((left / monthsLeft).round());
  }
  double? coverage;
  if (goal.kind == GoalKind.emergency &&
      essentialMonthlyAverage != null &&
      essentialMonthlyAverage > 0) {
    // تغطية بالأشهر: رصيد بالقروش ÷ متوسط شهري بالجنيه = نسبة، مش مبلغ.
    coverage = poundsFromPiastres(savedPiastres) / essentialMonthlyAverage;
  }
  return GoalProgress(
    goal: goal,
    savedPiastres: savedPiastres,
    matchedCount: matched,
    dueCount: due,
    monthsToTarget: months,
    projectedDate: projected,
    requiredMonthly: required,
    coverageMonths: coverage,
    essentialMonthlyAverage: essentialMonthlyAverage,
  );
}

/// متوسط المصروف الأساسي الشهري من الشهور الكاملة.
///
/// الأساسي بس: صندوق الطوارئ بيغطي اللي مابيتشالش. لو مفيش شهر كامل،
/// بيرجع null والرقم مايظهرش.
double? essentialMonthlyAverage(
  List<Map<String, dynamic>> transactions, {
  required DateTime now,
  Map<String, SpendingPriority> overrides = const <String, SpendingPriority>{},
  int maxMonths = 3,
}) {
  final List<CompleteMonth> months = completeMonths(
    transactions,
    now: now,
    maxMonths: maxMonths,
  );
  if (months.isEmpty) return null;
  double total = 0;
  for (final CompleteMonth month in months) {
    final PrioritySplit split = prioritySplit(
      transactions,
      now: month.month,
      overrides: overrides,
    );
    total += split.essential;
  }
  return total / months.length;
}

// ---------------------------------------------------------------------------
// ٢٥. نسبة الادخار
// ---------------------------------------------------------------------------

/// نسبة ادخار شهر واحد: (الدخل − المصروف + الاسترداد) ÷ الدخل.
class SavingsRateRow {
  const SavingsRateRow({
    required this.month,
    required this.income,
    required this.expense,
    required this.refund,
    required this.net,
    this.rate,
  });

  final DateTime month;
  final double income;
  final double expense;
  final double refund;
  final double net;

  /// النسبة، أو null لو مفيش دخل مسجل. القسمة على صفر مابتطلعش نسبة.
  final double? rate;

  bool get hasIncome => rate != null;
}

/// نسبة الادخار لكل شهر من [months] شهور (الشهر الحالي واللي قبله).
List<SavingsRateRow> savingsRates(
  List<Map<String, dynamic>> transactions, {
  required DateTime now,
  int months = 4,
}) {
  final List<SavingsRateRow> out = <SavingsRateRow>[];
  for (int i = 0; i < months; i++) {
    final DateTime month = DateTime(now.year, now.month - i, 1);
    final PeriodTotals totals = periodTotals(
      transactions,
      DateRange(month, monthAfter(month)),
    );
    final int income = piastresFromPounds(totals.income);
    final int net = piastresFromPounds(totals.net);
    out.add(
      SavingsRateRow(
        month: month,
        income: totals.income,
        expense: totals.expenseGross,
        refund: totals.refund,
        net: totals.net,
        rate: income > 0 ? net / income : null,
      ),
    );
  }
  return out;
}

/// متوسط نسبة الادخار على الشهور اللي فيها دخل.
double? averageSavingsRate(List<SavingsRateRow> rows) {
  double sum = 0;
  int count = 0;
  for (final SavingsRateRow row in rows) {
    final double? rate = row.rate;
    if (rate == null) continue;
    sum += rate;
    count++;
  }
  return count == 0 ? null : sum / count;
}

/// نسبة مئوية للعرض: `37٪`.
String percentText(double ratio) => '${(ratio * 100).round()}٪';
