// محرّك المساعد: كل جواب هنا بيتحسب من صفوف المستخدم المخزّنة في التطبيق.
//
// أربع قواعد ثابتة في الملف ده:
//  ١. مفيش شبكة ومفيش نموذج لغوي: كل الاستيرادات من ملفات التطبيق نفسه، وكل
//     رقم طالع من دالة موجودة فيه أصلًا (spending، budgets، commitments)،
//     فمفيش رقمين لنفس الحاجة في شاشتين.
//  ٢. كل رقم بيرجع مع الفترة اللي بيغطيها وعدد الصفوف اللي اتحسب منها، عشان
//     الرقم يبقى قابل للمراجعة مش مجرد رقم على الشاشة.
//  ٣. اللي مش ممكن يتحسب (مفيش حركات، مفيش ميزانية، مفيش راتب متسجل، مفيش
//     تاجر بالاسم ده) بيرجع فراغ صريح: مفيش رقم خالص، ومعاه السبب.
//  ٤. أي سؤال بره القايمة بيرجع «مش بفهم السؤال ده» مع أقرب سؤالين، مفيش
//     تخمين نية ولا جواب برقم مش محسوب.
import '../../analytics_range.dart';
import '../budgets/budget_rules.dart';
import '../../categories.dart';
import '../../commitments.dart';
import '../../instalments.dart';
import '../../merchant_alias.dart';
import '../../money_format.dart';
import '../../spending.dart';
import 'assistant_questions.dart';

/// صفوف المستخدم اللي المساعد بيحسب منها، في لقطة واحدة وقت فتح الشاشة.
///
/// الشاشة بتقرا القاعدة مرة واحدة عند الفتح، والجواب بياخد اللقطة دي بدل ما
/// يفتح القاعدة مع كل سؤال.
class AssistantData {
  const AssistantData({
    required this.transactions,
    required this.budgets,
    required this.plans,
    required this.subscriptions,
    required this.now,
  });

  /// نفس صفوف `transactions` اللي التحليلات والميزانيات بيقروا منها.
  final List<Map<String, dynamic>> transactions;

  final List<BudgetLimit> budgets;
  final List<InstalmentPlan> plans;
  final List<Map<String, dynamic>> subscriptions;

  /// ساعة الجواب. في التطبيق ساعة الجهاز، وفي الاختبار وقت ثابت.
  final DateTime now;
}

/// جواب واحد.
///
/// [amount] بيبقى null لما الرقم مش ممكن يتحسب، و[gaps] بتقول السبب. الشاشة
/// بتعرض [figure] (اللي طالع من [formatMoney]) وبس، فمفيش مكان بيكتب مبلغ
/// بإيده.
class AssistantAnswer {
  const AssistantAnswer({
    required this.asked,
    required this.title,
    required this.basis,
    this.amount,
    this.statement,
    this.details = const <String>[],
    this.gaps = const <String>[],
    this.refused = false,
    this.nearest = const <AssistantQuestionId>[],
    this.merchantChoices = const <String>[],
    this.categoryChoices = const <String>[],
  });

  /// السؤال زي ما اتكتب أو زي ما الشريحة ما قالته.
  final String asked;

  /// عنوان الجواب: اسم الرقم اللي تحت.
  final String title;

  /// الفترة اللي الرقم بيغطيها وعدد الصفوف اللي اتحسب منها.
  final String basis;

  /// الرقم اللي اتحسب، أو null لو مش ممكن يتحسب.
  final double? amount;

  /// جملة بتشرح الرقم أو الفرق. مالهاش رقم لو [amount] موجود.
  final String? statement;

  /// سطور تفاصيل كلها محسوبة: عدد الحركات، أعلى تصنيف تاني، الالتزامات.
  final List<String> details;

  /// اللي ناقص عشان الرقم يتحسب. الفراغ ده جزء من الجواب مش خطأ.
  final List<String> gaps;

  /// السؤال مش في القايمة.
  final bool refused;

  /// أقرب سؤالين لما السؤال يترفض.
  final List<AssistantQuestionId> nearest;

  /// تجار من سجله يختار منهم لما السؤال محتاج اسم تاجر.
  final List<String> merchantChoices;

  /// تصنيفات من سجله يختار منها لما السؤال محتاج تصنيف.
  final List<String> categoryChoices;

  bool get hasAmount => amount != null;

  /// المبلغ منسّق من الفورمات المشترك، مش من الشاشة.
  String? get figure => amount == null ? null : formatMoney(amount!);
}

/// السؤال المكتوب بالإيد: بيتحوّل لسؤال من القايمة أو لرفض.
AssistantAnswer askAssistant(AssistantData data, String text) {
  final String norm = normalizeArabic(text);
  final AssistantQuestionId? intent = _intentOf(norm, data);
  if (intent == null) return _refusal(text, norm);
  return answerFor(
    data,
    intent,
    asked: text,
    slot: _slotOf(intent, norm, data),
  );
}

/// جواب سؤال من القايمة: بيتنادى من شريحة، أو من الشات بعد ما النية اتحددت.
///
/// [slot] اسم التاجر أو التصنيف لما السؤال محتاجه.
AssistantAnswer answerFor(
  AssistantData data,
  AssistantQuestionId id, {
  String? asked,
  String? slot,
}) {
  final String question = asked ?? questionById(id).chip;
  switch (id) {
    case AssistantQuestionId.spentToday:
      return _spentToday(data, question);
    case AssistantQuestionId.spentThisMonth:
      return _spentThisMonth(data, question);
    case AssistantQuestionId.leftToSpend:
      return _leftToSpend(data, question);
    case AssistantQuestionId.biggestCategory:
      return _biggestCategory(data, question);
    case AssistantQuestionId.dueBeforePayday:
      return _dueBeforePayday(data, question);
    case AssistantQuestionId.spentAtMerchant:
      return _spentAtMerchant(data, question, slot);
    case AssistantQuestionId.categoryVsLastMonth:
      return _categoryVsLastMonth(data, question, slot);
  }
}

// ---------------------------------------------------------------- الأسئلة

AssistantAnswer _spentToday(AssistantData data, String asked) {
  final DateTime today = dayStart(data.now);
  final DateRange range = DateRange(
    today,
    DateTime(today.year, today.month, today.day + 1),
  );
  final String period =
      'الفترة: النهاردة ${_date(today)}، من 00:00 لـ ${_hm(data.now)}';
  if (data.transactions.isEmpty) {
    return _gapAnswer(
      asked: asked,
      title: 'المصروف النهاردة',
      basis: '$period.',
      why:
          'مفيش حركات مسجلة في التطبيق لسه، فمفيش رقم أطلع منه. '
          'لما الرسايل تتدخل، السؤال ده هيتحسب من الحركات.',
      nearest: const <AssistantQuestionId>[
        AssistantQuestionId.spentThisMonth,
        AssistantQuestionId.leftToSpend,
      ],
    );
  }
  final PeriodTotals totals = periodTotals(data.transactions, range);
  final int rows = spendingTransactionsIn(data.transactions, range).length;
  final List<String> details = <String>[];
  if (rows == 0) {
    details.add('مفيش ولا حركة مصروف مسجلة النهاردة، فالمجموع صفر.');
  }
  if (totals.refund > 0) {
    details.add(
      'رجعت ${formatMoney(totals.refund)} استرداد وكاش باك النهاردة.',
    );
  }
  return AssistantAnswer(
    asked: asked,
    title: 'المصروف النهاردة',
    amount: totals.expenseGross,
    basis: '$period، واتحسب من $rows حركة مصروف.',
    details: details,
  );
}

AssistantAnswer _spentThisMonth(AssistantData data, String asked) {
  final DateRange range = monthDateRange(data.now);
  final DateTime today = dayStart(data.now);
  final String period = 'الفترة: من ${_date(range.start)} لـ ${_date(today)}';
  if (data.transactions.isEmpty) {
    return _gapAnswer(
      asked: asked,
      title: 'المصروف الشهر ده',
      basis: '$period.',
      why: 'مفيش حركات مسجلة في التطبيق لسه، فمفيش رقم أطلع منه.',
      nearest: const <AssistantQuestionId>[
        AssistantQuestionId.spentToday,
        AssistantQuestionId.biggestCategory,
      ],
    );
  }
  final PeriodTotals totals = periodTotals(data.transactions, range);
  final int rows = spendingTransactionsIn(data.transactions, range).length;
  final List<String> details = <String>[];
  if (rows == 0) {
    details.add('مفيش ولا حركة مصروف مسجلة الشهر ده، فالمجموع صفر.');
  }
  if (totals.refund > 0) {
    details.add(
      'رجعت ${formatMoney(totals.refund)} استرداد وكاش باك الشهر ده.',
    );
  }
  return AssistantAnswer(
    asked: asked,
    title: 'المصروف الشهر ده',
    amount: totals.expenseGross,
    basis: '$period، واتحسب من $rows حركة مصروف.',
    details: details,
  );
}

AssistantAnswer _leftToSpend(AssistantData data, String asked) {
  final DateTime today = dayStart(data.now);
  final String period =
      'الفترة: الشهر ده، من ${_date(DateTime(today.year, today.month))} لـ ${_date(today)}';
  // الحدود في التطبيق بقت `BudgetLimit` من مسار الميزانيات، والمصروف لكل
  // تصنيف من نفس دالة الشاشة (`budgetSpendingByCategory`)، فالرقم هنا هو
  // الرقم اللي على الشاشة بالحرف.
  final List<BudgetLimit> limits = <BudgetLimit>[
    for (final BudgetLimit limit in data.budgets)
      if (limit.monthlyLimit > 0) limit,
  ];
  final Map<String, double> spentByCategory = budgetSpendingByCategory(
    data.transactions,
    now: data.now,
  );
  if (limits.isEmpty) {
    return _gapAnswer(
      asked: asked,
      title: 'الفاضل من الميزانية',
      basis: '$period.',
      why:
          'مفيش ميزانيات متسجلة، فمفيش «فاضل» أطلعه. الميزانية بتتحدد '
          'لتصنيف واحد من صفحة «ميزانية الشهر».',
      nearest: const <AssistantQuestionId>[
        AssistantQuestionId.spentThisMonth,
        AssistantQuestionId.biggestCategory,
      ],
    );
  }
  double totalLimit = 0;
  double totalSpent = 0;
  int over = 0;
  final List<BudgetLimit> byRisk = <BudgetLimit>[...limits];
  double spentOf(BudgetLimit limit) => spentByCategory[limit.categoryId] ?? 0;
  for (final BudgetLimit limit in limits) {
    totalLimit += limit.monthlyLimit;
    final double spent = spentOf(limit);
    totalSpent += spent;
    if (spent > limit.monthlyLimit) over++;
  }
  byRisk.sort(
    (BudgetLimit a, BudgetLimit b) =>
        (spentOf(b) - b.monthlyLimit).compareTo(spentOf(a) - a.monthlyLimit),
  );
  final double remaining = totalLimit - totalSpent;
  final List<String> details = <String>[
    'الميزانيات المتسجلة: ${formatMoney(totalLimit)} على ${limits.length} تصنيف، '
        'اتصرف منها ${formatMoney(totalSpent)}.',
  ];
  if (over > 0) {
    details.add('وفيه $over تصنيف عدّى حده.');
  }
  for (final BudgetLimit limit in byRisk.take(3)) {
    final double spent = spentOf(limit);
    final String label = categoryFor(limit.categoryId).label;
    details.add(
      spent > limit.monthlyLimit
          ? '$label: عدّى الحد بـ ${formatMoney(spent - limit.monthlyLimit)}'
          : '$label: فاضل ${formatMoney(limit.monthlyLimit - spent)} من ${formatMoney(limit.monthlyLimit)}',
    );
  }
  return AssistantAnswer(
    asked: asked,
    title: 'الفاضل من الميزانية',
    amount: remaining,
    statement: remaining < 0
        ? 'يعني عدّيت ميزانيات الشهر بـ ${formatMoney(-remaining)}.'
        : 'يعني لسه فاضل من ميزانيات الشهر.',
    basis: '$period.',
    details: details,
  );
}

AssistantAnswer _biggestCategory(AssistantData data, String asked) {
  final DateRange range = monthDateRange(data.now);
  final DateTime today = dayStart(data.now);
  final String period = 'الفترة: من ${_date(range.start)} لـ ${_date(today)}';
  final Map<String, double> byCategory = spendingByCategoryIn(
    data.transactions,
    range,
  );
  if (byCategory.isEmpty) {
    return _gapAnswer(
      asked: asked,
      title: 'أكبر تصنيف صرفت فيه',
      basis: '$period.',
      why: 'مفيش مصاريف مسجلة الشهر ده، فمفيش أكبر تصنيف.',
      nearest: const <AssistantQuestionId>[
        AssistantQuestionId.spentThisMonth,
        AssistantQuestionId.leftToSpend,
      ],
    );
  }
  final List<String> ids = byCategory.keys.toList()
    ..sort((String a, String b) {
      final int byAmount = byCategory[b]!.compareTo(byCategory[a]!);
      return byAmount != 0 ? byAmount : a.compareTo(b);
    });
  final String topId = ids.first;
  final AppCategory top = categoryById(topId);
  double total = 0;
  for (final double value in byCategory.values) {
    total += value;
  }
  final double topAmount = byCategory[topId]!;
  final int percent = total <= 0 ? 0 : (topAmount / total * 100).round();
  final List<String> details = <String>[
    'مصروف الشهر كله: ${formatMoney(total)} على ${byCategory.length} تصنيف.',
  ];
  if (ids.length > 1) {
    final AppCategory second = categoryById(ids[1]);
    details.add('بعده ${second.label} بـ ${formatMoney(byCategory[ids[1]]!)}.');
  }
  return AssistantAnswer(
    asked: asked,
    title: 'أكبر تصنيف صرفت فيه',
    amount: topAmount,
    statement: '${top.label}، $percent% من مصروف الشهر.',
    basis: '$period.',
    details: details,
  );
}

AssistantAnswer _dueBeforePayday(AssistantData data, String asked) {
  final DateTime today = dayStart(data.now);
  final _Payday? payday = _paydayOf(data);
  if (payday == null) {
    return _gapAnswer(
      asked: asked,
      title: 'المستحق قبل الراتب',
      basis: 'الفترة: من ${_date(today)} لحد الراتب، والراتب مش معروف.',
      why:
          'مفيش راتب مسجل في التطبيق مرتين على الأقل، فمش عارف يوم الراتب '
          'ومش هقدر أحدد «قبل الراتب» إمتى. أول ما راتبين يتسجلوا، السؤال '
          'ده هيتحسب من تاريخهم.',
      nearest: const <AssistantQuestionId>[
        AssistantQuestionId.spentThisMonth,
        AssistantQuestionId.leftToSpend,
      ],
    );
  }
  final DateTime next = _nextPayday(data.now, payday.dayOfMonth);
  final List<Commitment> all = upcomingCommitments(
    plans: data.plans,
    subscriptions: data.subscriptions,
    from: today,
    to: next,
  );
  final List<Commitment> upcoming = all
      .where((Commitment c) => !c.dueDate.isBefore(today))
      .toList();
  final List<Commitment> overdue = all
      .where((Commitment c) => c.dueDate.isBefore(today))
      .toList();
  double total = 0;
  for (final Commitment c in upcoming) {
    total += c.amount;
  }
  final List<String> details = <String>[];
  for (final Commitment c in upcoming.take(3)) {
    details.add('${c.name}: ${formatMoney(c.amount)} يوم ${_date(c.dueDate)}.');
  }
  if (upcoming.length > 3) {
    details.add('وفيه ${upcoming.length - 3} كمان في الفترة دي.');
  }
  if (upcoming.isEmpty) {
    details.add(
      data.plans.isEmpty && data.subscriptions.isEmpty
          ? 'مفيش أقساط ولا اشتراكات مثبتة في التطبيق.'
          : 'مفيش قسط ولا اشتراك مستحق في الفترة دي، فالمجموع صفر.',
    );
  }
  if (overdue.isNotEmpty) {
    double overdueTotal = 0;
    for (final Commitment c in overdue) {
      overdueTotal += c.amount;
    }
    details.add(
      'وفيه ${overdue.length} التزام متأخر بـ ${formatMoney(overdueTotal)} '
      'ومش داخل في الرقم فوق.',
    );
  }
  return AssistantAnswer(
    asked: asked,
    title: 'المستحق قبل الراتب',
    amount: total,
    statement:
        'الراتب المتوقع ${_date(next)}. '
        'آخر ${payday.samples.length} رواتب نزلوا يوم ${payday.dayOfMonth}.',
    basis:
        'الفترة: من ${_date(today)} لـ ${_date(next)}، '
        'والرقم مجموع ${upcoming.length} التزام من الأقساط والاشتراكات المثبتة.',
    details: details,
  );
}

AssistantAnswer _spentAtMerchant(
  AssistantData data,
  String asked,
  String? slot,
) {
  final String period =
      'الفترة: آخر 90 يوم، من ${_date(_daysAgo(data.now, 89))} لـ ${_date(data.now)}';
  final List<String> keys = _merchantKeys(data);
  final List<String> choices = _topMerchants(data);
  if (keys.isEmpty) {
    return _gapAnswer(
      asked: asked,
      title: 'الصرف عند تاجر',
      basis: '$period.',
      why: 'مفيش حركات مصروف في آخر 90 يوم، فمفيش تجار أطلع منهم رقم.',
      nearest: const <AssistantQuestionId>[
        AssistantQuestionId.spentThisMonth,
        AssistantQuestionId.spentToday,
      ],
    );
  }
  final String trimmed = (slot ?? '').trim();
  if (trimmed.isEmpty) {
    return _gapAnswer(
      asked: asked,
      title: 'الصرف عند تاجر',
      basis: '$period.',
      why:
          'السؤال ده محتاج اسم تاجر. اختار من التجار اللي في سجلك، أو اكتب '
          'الاسم في سؤالك (مثال: صرفت كام عند كارفور).',
      nearest: const <AssistantQuestionId>[
        AssistantQuestionId.biggestCategory,
        AssistantQuestionId.spentThisMonth,
      ],
      merchantChoices: choices,
    );
  }
  final String? key = _resolveMerchant(trimmed, keys);
  if (key == null) {
    return _gapAnswer(
      asked: asked,
      title: 'الصرف عند تاجر',
      basis: '$period.',
      why: 'مفيش تاجر في سجلك اسمه «$trimmed».',
      nearest: const <AssistantQuestionId>[
        AssistantQuestionId.spentThisMonth,
        AssistantQuestionId.biggestCategory,
      ],
      merchantChoices: choices,
    );
  }
  final DateRange range = DateRange(
    _daysAgo(data.now, 89),
    _tomorrow(data.now),
  );
  final DateRange thisMonth = monthDateRange(data.now);
  double total = 0;
  double monthTotal = 0;
  int count = 0;
  DateTime? lastWhen;
  double lastAmount = 0;
  for (final Map<String, dynamic> tx in spendingTransactionsIn(
    data.transactions,
    range,
  )) {
    if (merchantKey('${tx['title'] ?? ''}') != key) continue;
    final double amount = (tx['amount'] as num).toDouble();
    total += amount;
    count++;
    final DateTime? when = DateTime.tryParse(
      '${tx['received_at'] ?? tx['created_at'] ?? ''}',
    );
    if (when == null) continue;
    if (thisMonth.contains(when)) monthTotal += amount;
    if (lastWhen == null || when.isAfter(lastWhen)) {
      lastWhen = when;
      lastAmount = amount;
    }
  }
  final List<String> details = <String>[
    'عدد الحركات: $count.',
    'منهم الشهر ده: ${formatMoney(monthTotal)}.',
  ];
  if (lastWhen != null) {
    details.add('آخر حركة: ${formatMoney(lastAmount)} يوم ${_date(lastWhen)}.');
  }
  return AssistantAnswer(
    asked: asked,
    title: 'الصرف عند $key',
    amount: total,
    basis: '$period، واتحسب من $count حركة على التاجر ده.',
    details: details,
  );
}

AssistantAnswer _categoryVsLastMonth(
  AssistantData data,
  String asked,
  String? slot,
) {
  final DateRange thisMonth = monthDateRange(data.now);
  final DateTime today = dayStart(data.now);
  final DateTime lastMonthEnd = DateTime(today.year, today.month, 0);
  final String period =
      'الفترة: من ${_date(thisMonth.start)} لـ ${_date(today)}، '
      'مقابل ${_date(DateTime(today.year, today.month - 1))} لـ ${_date(lastMonthEnd)}';
  final String trimmed = (slot ?? '').trim();
  if (trimmed.isEmpty) {
    return _gapAnswer(
      asked: asked,
      title: 'مقارنة تصنيف بالشهر اللي فات',
      basis: '$period.',
      why:
          'السؤال ده محتاج اسم تصنيف. اختار من التصنيفات اللي صرفت فيها '
          'الشهر ده، أو اكتب الاسم في سؤالك (مثال: قارن المطاعم بالشهر اللي فات).',
      nearest: const <AssistantQuestionId>[
        AssistantQuestionId.biggestCategory,
        AssistantQuestionId.spentThisMonth,
      ],
      categoryChoices: _topCategoryLabels(data),
    );
  }
  final AppCategory? category = _categoryByLabel(trimmed);
  if (category == null) {
    return _gapAnswer(
      asked: asked,
      title: 'مقارنة تصنيف بالشهر اللي فات',
      basis: '$period.',
      why: 'مفيش تصنيف في التطبيق اسمه «$trimmed».',
      nearest: const <AssistantQuestionId>[
        AssistantQuestionId.biggestCategory,
        AssistantQuestionId.spentThisMonth,
      ],
      categoryChoices: _topCategoryLabels(data),
    );
  }
  final double current =
      spendingByCategoryIn(data.transactions, thisMonth)[category.id] ?? 0;
  final double previous =
      spendingByCategoryIn(
        data.transactions,
        monthDateRange(DateTime(today.year, today.month - 1)),
      )[category.id] ??
      0;
  if (current == 0 && previous == 0) {
    return _gapAnswer(
      asked: asked,
      title: '${category.label}: الشهر ده مقابل اللي فات',
      basis: '$period.',
      why:
          'مفيش مصاريف على «${category.label}» الشهر ده ولا الشهر اللي فات، '
          'فمفيش حاجة تتقارن.',
      nearest: const <AssistantQuestionId>[
        AssistantQuestionId.biggestCategory,
        AssistantQuestionId.spentThisMonth,
      ],
      categoryChoices: _topCategoryLabels(data),
    );
  }
  final String comparison;
  if (previous <= 0) {
    comparison =
        'مفيش مصاريف على التصنيف ده الشهر اللي فات، '
        'فمفيش نسبة مقارنة، الرقم ده كله جديد.';
  } else {
    final double diff = current - previous;
    final int percent = (diff.abs() / previous * 100).round();
    comparison = diff == 0
        ? 'زي الشهر اللي فات بالظبط.'
        : '${diff > 0 ? 'زيادة' : 'أقل'} ${formatMoney(diff.abs())} ($percent%) '
              'عن الشهر اللي فات.';
  }
  return AssistantAnswer(
    asked: asked,
    title: '${category.label}: الشهر ده مقابل اللي فات',
    amount: current,
    statement: 'الشهر اللي فات: ${formatMoney(previous)}. $comparison',
    basis: '$period.',
  );
}

// ------------------------------------------------------------- الرفض

AssistantAnswer _refusal(String asked, String norm) {
  return AssistantAnswer(
    asked: asked,
    title: 'مش بفهم السؤال ده',
    statement:
        'بجاوب بس على الأسئلة المكتوبة اللي فوق. مفيش تخمين: لو السؤال '
        'مش في القايمة، مش هطلعلك رقم. دي أقرب سؤالين لسؤالك.',
    basis:
        'القايمة فيها ${kAssistantQuestions.length} أسئلة، وكلها بتتحسب من '
        'حركاتك المسجلة في التطبيق.',
    refused: true,
    nearest: _nearestQuestions(norm),
  );
}

/// أقرب سؤالين لسؤال مش في القايمة، بترتيب ثابت.
///
/// الترتيب بعدد كلمات السؤال اللي موجودة في صياغة السؤال أو كلماته. التعادل
/// بيحسمه ترتيب القايمة، فالسؤال الواحد بياخد نفس الاقتراحين في كل مرة.
List<AssistantQuestionId> _nearestQuestions(String norm) {
  final List<String> words = norm
      .split(' ')
      .where((String w) => w.length >= 2 && !_stopWords.contains(w))
      .toList();
  final Map<AssistantQuestionId, int> score = <AssistantQuestionId, int>{};
  for (final AssistantQuestion question in kAssistantQuestions) {
    final String hay = normalizeArabic(
      '${question.chip} ${question.keywords.join(' ')}',
    );
    int hits = 0;
    for (final String word in words) {
      if (hay.contains(word)) hits++;
    }
    score[question.id] = hits;
  }
  final List<AssistantQuestion> ranked =
      List<AssistantQuestion>.of(kAssistantQuestions)
        ..sort((AssistantQuestion a, AssistantQuestion b) {
          final int byScore = (score[b.id] ?? 0).compareTo(score[a.id] ?? 0);
          if (byScore != 0) return byScore;
          return kAssistantQuestions
              .indexOf(a)
              .compareTo(kAssistantQuestions.indexOf(b));
        });
  return ranked.take(2).map((AssistantQuestion q) => q.id).toList();
}

// ------------------------------------------------------- تحديد النية

/// كلمات مش بتدل على سؤال: بتتشال قبل ما نشوف السؤال عن أنهي حاجة.
const Set<String> _stopWords = <String>{
  'صرفت',
  'كام',
  'في',
  'عند',
  'من',
  'علي',
  'على',
  'انا',
  'عن',
  'يا',
  'و',
  'هل',
  'ايه',
  'اللي',
  'بكام',
  'مصروف',
  'مصاريف',
  'النهارده',
  'انهارده',
  'اليوم',
  'الشهر',
  'ده',
  'دي',
  'فات',
  'الماضي',
  'بس',
  'لو',
  'سمحت',
  'قولي',
  'عايز',
  'اعرف',
};

/// النية من نص السؤال، أو null لو السؤال بره القايمة.
///
/// الترتيب مقصود: الأسئلة اللي ليها كلمة مميزة بتتفحص الأول، وبعدين الأسئلة
/// العامة. «الشهر اللي فات» لازم تتفحص قبل «الشهر ده» وإلا سؤال المقارنة
/// كان هيبقى سؤال مصروف الشهر.
AssistantQuestionId? _intentOf(String norm, AssistantData data) {
  bool hasAny(List<String> words) =>
      words.any((String w) => norm.contains(normalizeArabic(w)));

  if (hasAny(<String>['تاجر', 'متجر', 'محل', 'متاجر'])) {
    return AssistantQuestionId.spentAtMerchant;
  }
  if (hasAny(<String>['قارن', 'مقارنة', 'مقارنه'])) {
    return AssistantQuestionId.categoryVsLastMonth;
  }
  if (hasAny(<String>['فات', 'الماضي', 'السابق']) && hasAny(<String>['شهر'])) {
    return AssistantQuestionId.categoryVsLastMonth;
  }
  if (hasAny(<String>['مستحق', 'مستحقات', 'الراتب', 'المرتب', 'قسط'])) {
    return AssistantQuestionId.dueBeforePayday;
  }
  if (hasAny(<String>['جاي', 'جاية', 'هيتخصم']) && hasAny(<String>['عليا'])) {
    return AssistantQuestionId.dueBeforePayday;
  }
  if (hasAny(<String>['فاضل', 'فاضلي', 'الباقي', 'باقي'])) {
    return AssistantQuestionId.leftToSpend;
  }
  if (hasAny(<String>['اكبر', 'اكتر', 'اكثر', 'اعلي']) &&
      hasAny(<String>['تصنيف', 'تصنيفات', 'بند'])) {
    return AssistantQuestionId.biggestCategory;
  }
  // سؤال المصروف محتاج كلمة صرف مع كلمة الوقت: «النهاردة» لوحدها في سؤال عن
  // الطقس مثلًا مش سؤال مصروف، ومش هنرد عليه برقم صرف.
  final bool asksSpending = hasAny(<String>[
    'صرفت',
    'مصروف',
    'مصاريف',
    'اتصرف',
    'صرف',
  ]);
  if (asksSpending && hasAny(<String>['النهارده', 'انهارده', 'اليوم'])) {
    return AssistantQuestionId.spentToday;
  }
  if (asksSpending && hasAny(<String>['الشهر'])) {
    return AssistantQuestionId.spentThisMonth;
  }
  if (_merchantInText(norm, _merchantKeys(data)) != null) {
    return AssistantQuestionId.spentAtMerchant;
  }
  if (hasAny(<String>['صرفت']) && hasAny(<String>['عند', 'في'])) {
    return AssistantQuestionId.spentAtMerchant;
  }
  return null;
}

/// الاسم اللي السؤال محتاجه: تاجر أو تصنيف.
String? _slotOf(AssistantQuestionId id, String norm, AssistantData data) {
  switch (id) {
    case AssistantQuestionId.spentAtMerchant:
      return _merchantInText(norm, _merchantKeys(data)) ??
          _looseMerchantQuery(norm);
    case AssistantQuestionId.categoryVsLastMonth:
      return _categoryInText(norm)?.label;
    default:
      return null;
  }
}

// --------------------------------------------------------- التجار والتصنيفات

/// التجار اللي في سجله خلال آخر 90 يوم، بمفاتيح التطبيق نفسها.
List<String> _merchantKeys(AssistantData data) {
  final DateRange range = DateRange(
    _daysAgo(data.now, 89),
    _tomorrow(data.now),
  );
  final Set<String> keys = <String>{};
  for (final Map<String, dynamic> tx in spendingTransactionsIn(
    data.transactions,
    range,
  )) {
    final String key = merchantKey('${tx['title'] ?? ''}');
    if (key.isNotEmpty) keys.add(key);
  }
  return keys.toList()..sort();
}

/// أعلى التجار صرفًا في آخر 90 يوم، للشرائح اللي بيختار منها.
List<String> _topMerchants(AssistantData data, {int limit = 5}) {
  final DateRange range = DateRange(
    _daysAgo(data.now, 89),
    _tomorrow(data.now),
  );
  final Map<String, double> sums = <String, double>{};
  for (final Map<String, dynamic> tx in spendingTransactionsIn(
    data.transactions,
    range,
  )) {
    final String key = merchantKey('${tx['title'] ?? ''}');
    if (key.isEmpty) continue;
    sums[key] = (sums[key] ?? 0) + (tx['amount'] as num).toDouble();
  }
  final List<String> keys = sums.keys.toList()
    ..sort((String a, String b) {
      final int byAmount = sums[b]!.compareTo(sums[a]!);
      return byAmount != 0 ? byAmount : a.compareTo(b);
    });
  return keys.take(limit).toList();
}

/// تاجر من سجله اتكتب في السؤال.
String? _merchantInText(String norm, List<String> keys) {
  String? best;
  for (final String key in keys) {
    final String clean = normalizeArabic(key);
    if (clean.length < 2 || !norm.contains(clean)) continue;
    if (best == null || key.length > best.length) best = key;
  }
  return best;
}

/// اسم التاجر اللي المستخدم كتبه في سؤال صرف، مش تاجر معروف في سجله.
///
/// ده بيخلي «صرفت كام في كاريير» تبقى سؤال عن تاجر، والجواب يقول إن الاسم ده
/// مش في سجله بدل ما ياخده سؤال مصروف عام.
String? _looseMerchantQuery(String norm) {
  final List<String> words = norm.split(' ');
  final bool asksAboutMerchant =
      words.contains('صرفت') && (words.contains('عند') || words.contains('في'));
  if (!asksAboutMerchant) return null;
  final List<String> left = words
      .where((String w) => w.isNotEmpty && !_stopWords.contains(w))
      .toList();
  if (left.isEmpty) return null;
  return left.join(' ');
}

/// مفتاح التاجر اللي بيتسأل عنه. الاسم بالظبط الأول، وبعدين الاسم اللي جواه.
String? _resolveMerchant(String query, List<String> keys) {
  final String q = normalizeArabic(query);
  if (q.isEmpty) return null;
  for (final String key in keys) {
    if (normalizeArabic(key) == q) return key;
  }
  String? best;
  for (final String key in keys) {
    final String clean = normalizeArabic(key);
    if (clean.isEmpty) continue;
    final bool matches =
        (q.length >= 3 && clean.contains(q)) ||
        (clean.length >= 3 && q.contains(clean));
    if (!matches) continue;
    if (best == null || key.length < best.length) best = key;
  }
  return best;
}

/// تصنيف مكتوب في السؤال. الأطول بيفوز، عشان «مطاعم» ما تتلبسش بـ«أكل».
AppCategory? _categoryInText(String norm) {
  AppCategory? best;
  int bestLength = 0;
  for (final AppCategory category in kAllCategories) {
    if (category.kind != CategoryKind.expense) continue;
    final String name = normalizeArabic(category.label);
    if (name.length < 3 || !norm.contains(name)) continue;
    if (name.length > bestLength) {
      best = category;
      bestLength = name.length;
    }
  }
  return best;
}

/// التصنيف من اسمه زي ما ظهر في شريحة أو في سؤال.
AppCategory? _categoryByLabel(String slot) {
  final String q = normalizeArabic(slot);
  if (q.isEmpty) return null;
  for (final AppCategory category in kAllCategories) {
    if (normalizeArabic(category.label) == q) return category;
  }
  return _categoryInText(q);
}

/// التصنيفات اللي عليها مصروف الشهر ده، الأعلى الأول، للشرائح.
List<String> _topCategoryLabels(AssistantData data, {int limit = 6}) {
  final Map<String, double> sums = spendingByCategoryIn(
    data.transactions,
    monthDateRange(data.now),
  );
  final List<String> ids = sums.keys.toList()
    ..sort((String a, String b) {
      final int byAmount = sums[b]!.compareTo(sums[a]!);
      return byAmount != 0 ? byAmount : a.compareTo(b);
    });
  return ids.take(limit).map((String id) => categoryById(id).label).toList();
}

// ------------------------------------------------------------- الراتب

/// يوم الراتب اللي اتعرّف من سجله.
class _Payday {
  const _Payday({required this.dayOfMonth, required this.samples});

  final int dayOfMonth;
  final List<DateTime> samples;
}

/// يوم الراتب من رواتب سجّلها التطبيق: أكتر يوم متكرر في آخر ٣ رواتب.
///
/// أقل من راتبين مش تاريخ: راتب واحد ممكن يكون استثناء، ومش هنبني عليه
/// «قبل الراتب» إمتى.
_Payday? _paydayOf(AssistantData data) {
  final List<DateTime> dates = <DateTime>[];
  for (final Map<String, dynamic> tx in data.transactions) {
    if (tx['type'] != 'credit') continue;
    if (isNeutralMovement(tx) || isRefundCredit(tx)) continue;
    if (categoryFor(tx['category']?.toString()).id != 'salary') continue;
    final DateTime? when = DateTime.tryParse(
      '${tx['received_at'] ?? tx['created_at'] ?? ''}',
    );
    if (when == null) continue;
    dates.add(when);
  }
  if (dates.length < 2) return null;
  dates.sort((DateTime a, DateTime b) => b.compareTo(a));
  final List<DateTime> last = dates.take(3).toList();
  final Map<int, int> counts = <int, int>{};
  for (final DateTime date in last) {
    counts[date.day] = (counts[date.day] ?? 0) + 1;
  }
  int bestDay = last.first.day;
  int bestCount = 0;
  for (final DateTime date in last) {
    final int count = counts[date.day] ?? 0;
    if (count > bestCount) {
      bestCount = count;
      bestDay = date.day;
    }
  }
  return _Payday(dayOfMonth: bestDay, samples: last);
}

/// أول يوم راتب جاي بعد [now]، بنفس يوم الراتب (وبآخر يوم في الشهر لو الشهر
/// أقصر).
DateTime _nextPayday(DateTime now, int dayOfMonth) {
  final DateTime today = dayStart(now);
  DateTime inMonth(int year, int month) {
    final int lastDay = DateTime(year, month + 1, 0).day;
    return DateTime(year, month, dayOfMonth.clamp(1, lastDay));
  }

  final DateTime thisMonth = inMonth(today.year, today.month);
  if (thisMonth.isBefore(today)) {
    return inMonth(today.year, today.month + 1);
  }
  return thisMonth;
}

// ------------------------------------------------------------- أدوات

AssistantAnswer _gapAnswer({
  required String asked,
  required String title,
  required String basis,
  required String why,
  required List<AssistantQuestionId> nearest,
  List<String> merchantChoices = const <String>[],
  List<String> categoryChoices = const <String>[],
}) {
  return AssistantAnswer(
    asked: asked,
    title: title,
    basis: basis,
    gaps: <String>[why],
    nearest: nearest,
    merchantChoices: merchantChoices,
    categoryChoices: categoryChoices,
  );
}

DateTime _daysAgo(DateTime now, int days) =>
    DateTime(now.year, now.month, now.day - days);

DateTime _tomorrow(DateTime now) => DateTime(now.year, now.month, now.day + 1);

String _two(int value) => value.toString().padLeft(2, '0');

String _date(DateTime value) =>
    '${_two(value.day)}/${_two(value.month)}/${value.year}';

String _hm(DateTime value) => '${_two(value.hour)}:${_two(value.minute)}';
