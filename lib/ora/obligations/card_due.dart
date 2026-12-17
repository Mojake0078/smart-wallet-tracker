// البند ٢٨: كروت الائتمان بموعد سداد وتذكير.
//
// اللي كان موجود: الحد الائتماني والمتاح بس (كارت المعاملة بيعرض «الحد
// الائتماني المتاح»). الناقص: موعد السداد، والحد الأدنى، وتذكير قبل الموعد.
//
// القرارات:
//   • يوم السداد ويوم كشف الحساب والحد الأدنى بيتكتبوا بمعرفة المستخدم في
//     جدولنا (`ora_card_terms`)، مفيش نسبة افتراضية بنحسبها من عندنا: «الحد
//     الأدنى» رقم من البنك، والتطبيق مش بيخترع أرقام.
//   • المتاح = الحد − اللي على الكارت. رصيد كارت الائتمان في التطبيق هو
//     المديونية (زي ما `account_types.dart` بيقول)، فالمتاح = الحد − الرصيد.
//   • التذكير بيتحسب بنفس قاعدة تذكير الاشتراك: ٩ الصبح بتوقيت الجهاز قبل
//     الموعد بعدد أيام. ولو وقته فات أو الإذن مقفول، الشاشة بتقول إن التنبيه
//     مش هيتنبه — مش بتقول «اتظبط» وهي عارفة إنه مش هينطلق.
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../instalments.dart';
import '../../money_format.dart';

/// ساعة التذكير بتوقيت الجهاز، زي تذكير الاشتراك.
const int kCardReminderHour = 9;

/// الافتراضي قبل الموعد بيومين.
const int kCardDefaultReminderDays = 2;

/// الأيام اللي المستخدم بيختار منها.
const List<int> kCardReminderDaysOptions = <int>[1, 2, 3, 7];

/// الحد الأعلى المقبول لو الرقم جاي بايظ من الداتابيز.
const int kCardMaxReminderDays = 30;

/// شروط كارت الائتمان: اللي المستخدم كتبه، واللي الحساب بيعرفه.
@immutable
class CardTerms {
  const CardTerms({
    required this.accountId,
    required this.cardName,
    required this.last4,
    required this.used,
    this.creditLimit,
    this.dueDay,
    this.statementDay,
    this.minimumDue,
    this.reminderDaysBefore = kCardDefaultReminderDays,
    this.reminderEnabled = true,
  });

  final int accountId;

  /// اسم البنك زي ما الحساب مسجّله.
  final String cardName;
  final String last4;

  /// اللي على الكارت (مديونية).
  final double used;
  final double? creditLimit;
  final int? dueDay;
  final int? statementDay;

  /// الحد الأدنى اللي البنك بيطلبه. null معناها «مش محدد».
  final double? minimumDue;
  final int reminderDaysBefore;
  final bool reminderEnabled;

  /// المتاح = الحد − المديونية. من غير حد مسجّل مفيش متاح نحسبه.
  double? get availableLimit {
    final double? limit = creditLimit;
    if (limit == null) return null;
    return math.max(0, limit - used).toDouble();
  }

  bool get hasDueDay => dueDay != null && (dueDay ?? 0) >= 1;

  /// الحساب من صف `accounts` وصف `ora_card_terms` (لو موجود).
  static CardTerms fromRows(
    Map<String, Object?> account, {
    Map<String, Object?>? terms,
  }) {
    final Object? dueDayColumn = terms?['due_day'] ?? account['due_day'];
    final Object? statementColumn =
        terms?['statement_day'] ?? account['statement_day'];
    final Object? minimumColumn = terms?['minimum_due'];
    final int? reminderDays = (terms?['reminder_days_before'] as num?)?.toInt();
    final Object? enabledColumn = terms?['reminder_enabled'];
    return CardTerms(
      accountId: (account['id'] as num?)?.toInt() ?? 0,
      cardName: '${account['bank_name'] ?? ''}'.trim(),
      last4: '${account['last4'] ?? ''}',
      used: (account['balance'] as num?)?.toDouble() ?? 0,
      creditLimit: (account['credit_limit'] as num?)?.toDouble(),
      dueDay: (dueDayColumn as num?)?.toInt(),
      statementDay: (statementColumn as num?)?.toInt(),
      minimumDue: (minimumColumn as num?)?.toDouble(),
      reminderDaysBefore: (reminderDays ?? kCardDefaultReminderDays)
          .clamp(0, kCardMaxReminderDays),
      reminderEnabled:
          enabledColumn == null || (enabledColumn as num).toInt() != 0,
    );
  }

  CardTerms copyWith({
    int? dueDay,
    int? statementDay,
    double? minimumDue,
    int? reminderDaysBefore,
    bool? reminderEnabled,
  }) =>
      CardTerms(
        accountId: accountId,
        cardName: cardName,
        last4: last4,
        used: used,
        creditLimit: creditLimit,
        dueDay: dueDay ?? this.dueDay,
        statementDay: statementDay ?? this.statementDay,
        minimumDue: minimumDue ?? this.minimumDue,
        reminderDaysBefore: reminderDaysBefore ?? this.reminderDaysBefore,
        reminderEnabled: reminderEnabled ?? this.reminderEnabled,
      );
}

/// يوم في شهر مقصوص على آخر يوم فيه (٣١ في شهر ٣٠ يوم = ٣٠).
DateTime _dayInMonth(int year, int month, int day) {
  final int lastDay = DateTime(year, month + 1, 0).day;
  return DateTime(year, month, day > lastDay ? lastDay : day);
}

/// موعد السداد الجاي من [now]: الشهر ده لو اليوم لسه ما عدّاش، وإلا اللي بعده.
DateTime? nextDueDate(int? dueDay, DateTime now) {
  if (dueDay == null || dueDay < 1) return null;
  final DateTime today = DateTime(now.year, now.month, now.day);
  final DateTime thisMonth = _dayInMonth(now.year, now.month, dueDay);
  if (!thisMonth.isBefore(today)) return thisMonth;
  final DateTime nextMonth = now.month == 12
      ? DateTime(now.year + 1, 1)
      : DateTime(now.year, now.month + 1);
  return _dayInMonth(nextMonth.year, nextMonth.month, dueDay);
}

/// كام يوم فاضل على الموعد (سالب يعني فات).
int? daysUntilDue(int? dueDay, DateTime now) {
  final DateTime? due = nextDueDate(dueDay, now);
  if (due == null) return null;
  return due.difference(DateTime(now.year, now.month, now.day)).inDays;
}

/// «بكرة» / «بعد ٥ أيام» / «النهاردة» — نفس منطق تذكير القسط.
String dueLabel(int? dueDay, DateTime now) {
  final DateTime? due = nextDueDate(dueDay, now);
  if (due == null) return 'مفيش موعد سداد متسجل';
  return relativeDaysLabel(due, now);
}

/// وقت التذكير: ٩ الصبح قبل الموعد بعدد أيام. null لو الوقت فات أو مفيش موعد.
DateTime? cardReminderTime({
  required int? dueDay,
  required int daysBefore,
  required DateTime now,
}) {
  final DateTime? due = nextDueDate(dueDay, now);
  if (due == null) return null;
  final int days = daysBefore.clamp(0, kCardMaxReminderDays);
  final DateTime target = due.subtract(Duration(days: days));
  final DateTime at =
      DateTime(target.year, target.month, target.day, kCardReminderHour);
  if (!at.isAfter(now)) return null;
  return at;
}

/// حالات التذكير. كل حالة ليها جملة واحدة بتظهر للمستخدم، واللي مش هيتنبه
/// بيقول إنه مش هيتنبه وليه.
enum CardReminderState {
  /// مفيش يوم سداد، فمفيش موعد يتذكّر.
  noDueDay,

  /// المستخدم قافل التذكير للكارت ده.
  off,

  /// ميعاد التذكير فات (الموعد قريب أكتر من عدد الأيام).
  past,

  /// الإذن مقفول، فالنظام مش هيبعت حاجة.
  noPermission,

  /// النظام رفض الجدولة.
  failed,

  /// التنبيه متظبط.
  scheduled,
}

@immutable
class CardReminderStatus {
  const CardReminderStatus({
    required this.state,
    required this.text,
    this.at,
  });

  final CardReminderState state;

  /// الجملة اللي الشاشة بتعرضها زي ما هي.
  final String text;

  /// وقت التنبيه لو اتنبّه فعلًا.
  final DateTime? at;

  bool get willFire => state == CardReminderState.scheduled;
}

/// نص التذكير: اسم الكارت والمبلغ واليوم مكتوبين صريح.
String cardReminderBody({
  required String cardName,
  required double? minimumDue,
  required DateTime due,
}) {
  final String name = cardName.isEmpty ? 'كارت الائتمان' : cardName;
  final String amount = minimumDue == null
      ? 'الحد الأدنى مش متسجل'
      : 'الحد الأدنى ${formatMoney(minimumDue)}';
  return '$name — $amount، والسداد يوم ${shortArabicDate(due)}.';
}

const String kCardReminderTitle = 'موعد سداد الكارت';

/// حالة التذكير من غير أي بلجن: القرار هنا، والجدولة في `reminders.dart`.
CardReminderStatus cardReminderStatus({
  required CardTerms terms,
  required DateTime now,
}) {
  final DateTime? due = nextDueDate(terms.dueDay, now);
  if (due == null) {
    return const CardReminderStatus(
      state: CardReminderState.noDueDay,
      text: 'مفيش يوم سداد متسجل، فمفيش تذكير هيتنبه.',
    );
  }
  if (!terms.reminderEnabled) {
    return const CardReminderStatus(
      state: CardReminderState.off,
      text: 'التذكير مقفول للكارت ده.',
    );
  }
  final DateTime? at = cardReminderTime(
    dueDay: terms.dueDay,
    daysBefore: terms.reminderDaysBefore,
    now: now,
  );
  if (at == null) {
    return CardReminderStatus(
      state: CardReminderState.past,
      text: 'ميعاد التذكير فات (السداد ${relativeDaysLabel(due, now)})، '
          'فالتنبيه مش هيتنبه قبل الموعد ده.',
    );
  }
  return CardReminderStatus(
    state: CardReminderState.scheduled,
    text: 'التنبيه متظبط يوم ${shortArabicDate(at)} الساعة 9 الصبح.',
    at: at,
  );
}

/// الحالة اللي بترجع بعد محاولة الجدولة الفعلية: الإذن أو النظام ممكن يمنعوا.
CardReminderStatus cardReminderAfterAttempt({
  required CardReminderStatus planned,
  required bool permissionGranted,
  required bool scheduled,
}) {
  if (planned.state != CardReminderState.scheduled) return planned;
  if (!permissionGranted) {
    return const CardReminderStatus(
      state: CardReminderState.noPermission,
      text: 'إذن الإشعارات مقفول للتطبيق، فالتنبيه مش هيتنبه. '
          'افتح إعدادات النظام واسمح بالإشعارات.',
    );
  }
  if (!scheduled) {
    return const CardReminderStatus(
      state: CardReminderState.failed,
      text: 'النظام رفض يظبط التنبيه، فمش هيتنبه.',
    );
  }
  return planned;
}
