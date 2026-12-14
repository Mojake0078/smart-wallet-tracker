// التذكير قبل التجديد: القرارات بس، من غير بلجن ولا إذن.
//
// الملف ده بيثبت: امتى التذكير بيتبعت، ومين الاشتراكات اللي ليها تذكير،
// وإن الاشتراك الموقوف أو اللي اتشال أو اللي تذكيره مقفول مابيبعتش حاجة.
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/renewal_reminders.dart';

Map<String, dynamic> sub({
  int id = 1,
  String label = 'نتفليكس',
  double amount = 165,
  String? nextDue = '2026-12-20T00:00:00.000',
  int enabled = 1,
  int reminderEnabled = 1,
  int daysBefore = 2,
}) =>
    <String, dynamic>{
      'id': id,
      'label': label,
      'amount': amount,
      'cadence_days': 30,
      'next_due_at': nextDue,
      'enabled': enabled,
      'reminder_enabled': reminderEnabled,
      'reminder_days_before': daysBefore,
    };

void main() {
  test('التذكير قبل الخصم بيومين، الساعة ٩ الصبح', () {
    final DateTime? at = reminderTimeFor(
      dueAt: DateTime(2026, 12, 20),
      daysBefore: 2,
      now: DateTime(2026, 12, 1, 12),
    );
    expect(at, DateTime(2026, 12, 18, kReminderHour));
  });

  test('وقت التذكير فات: مفيش تذكير في الماضي', () {
    expect(
      reminderTimeFor(
        dueAt: DateTime(2026, 12, 4),
        daysBefore: 3,
        now: DateTime(2026, 12, 3, 8),
      ),
      isNull,
      reason: 'المفروض كان يوم ١ الساعة ٩، والوقت عدّى',
    );
  });

  test('يوم الخصم نفسه (٠ يوم): التنبيه بيتبعت الصبح قبل الخصم', () {
    expect(
      reminderTimeFor(
        dueAt: DateTime(2026, 12, 20),
        daysBefore: 0,
        now: DateTime(2026, 12, 20, 1),
      ),
      DateTime(2026, 12, 20, kReminderHour),
    );
  });

  test('مفيش تاريخ خصم جاي: مفيش تذكير', () {
    expect(
      reminderTimeFor(dueAt: null, daysBefore: 2, now: DateTime(2026, 12, 1)),
      isNull,
    );
  });

  test('التخطيط بيختار الاشتراكات الشغالة اللي تذكيرها مفتوح بس', () {
    final List<PlannedReminder> plan = planReminders(
      <Map<String, dynamic>>[
        sub(id: 1),
        sub(id: 2, enabled: 0),
        sub(id: 3, reminderEnabled: 0),
        sub(id: 4, nextDue: null),
        sub(id: 5, nextDue: '2026-12-02T00:00:00.000'),
      ],
      now: DateTime(2026, 12, 1, 12),
    );
    expect(plan.map((PlannedReminder r) => r.subscriptionId), <int>[1]);
  });

  test('تذكير واحد لكل اشتراك، والمعرّف مشتق من رقمه', () {
    final List<PlannedReminder> plan = planReminders(
      <Map<String, dynamic>>[sub(id: 7)],
      now: DateTime(2026, 12, 1, 12),
    );
    expect(plan.length, 1);
    expect(subscriptionReminderId(7), isNot(subscriptionReminderId(8)));
    expect(subscriptionReminderId(7), subscriptionReminderId(7));
  });

  test('نص التنبيه فيه الاسم والمبلغ والتاريخ', () {
    final String body = reminderBodyFor(
      label: 'نتفليكس',
      amount: 165,
      dueAt: DateTime(2026, 12, 20),
    );
    expect(body, contains('نتفليكس'));
    expect(body, contains('165'));
    expect(body, contains('20 ديسمبر'));
  });

  test('عدد الأيام اللي جاي من الداتابيز بايظ: بيرجع للافتراضي', () {
    expect(reminderDaysOf(<String, dynamic>{'reminder_days_before': null}),
        kDefaultReminderDaysBefore);
    expect(reminderDaysOf(<String, dynamic>{'reminder_days_before': 999}),
        kMaxReminderDaysBefore);
  });
}
