// بند ٥٦ — الالتزامات وتذكيرها.
//
// اللي بيتأكد: خطة التذكيرات الحقيقية (planReminders) بتطلع تذكير واحد لكل
// التزام مستحق، بوقت الساعة ٩ صباح اليوم اللي قبله، وبمعرّف مشتق من رقم
// الاشتراك (73000 + الرقم) فمستحيل يتكرر أو يتلخبط، والالتزام اللي تذكيره
// مقفول أو الموقوف مابيدخلش الخطة أصلًا.
//
// اللي مش هنا: نداء الجدولة نفسه (zonedSchedule على قناة النظام) — ده محتاج
// تسجيل بلجن الإشعارات على جهاز، ومش بيتنفّذ في اختبار على المضيف. البند ده
// متغطي في جزئه اللي بيتحسب، والجزء اللي بيلمس النظام متسجل كحاجة محتاجة جهاز.
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/renewal_reminders.dart';

Map<String, dynamic> _sub({
  required int id,
  required String label,
  required double amount,
  required String? nextDue,
  bool enabled = true,
  bool reminder = true,
  int daysBefore = 1,
}) => <String, dynamic>{
  'id': id,
  'label': label,
  'amount': amount,
  'next_due_at': nextDue,
  'enabled': enabled ? 1 : 0,
  'reminder_enabled': reminder ? 1 : 0,
  'reminder_days_before': daysBefore,
  'billing_day': 18,
  'cadence_days': 30,
  'merchant_key': label,
};

void main() {
  test('تذكير واحد لكل التزام مستحق، بمعرّفه ووقته', () {
    // ٨ الصبح: تذكير الالتزام المستحق بكرة (٩ الصبح النهاردة) لسه جاي.
    final DateTime now = DateTime(2026, 12, 17, 8);
    final List<PlannedReminder> plan = planReminders(<Map<String, dynamic>>[
      _sub(
        id: 7,
        label: 'نتفليكس',
        amount: 250,
        nextDue: '2026-12-18T00:00:00.000',
      ),
      _sub(
        id: 9,
        label: 'سبوتيفاي',
        amount: 120,
        nextDue: '2026-12-28T00:00:00.000',
      ),
      // تذكيره مقفول: مابيدخلش الخطة.
      _sub(
        id: 11,
        label: 'مقفول',
        amount: 90,
        nextDue: '2026-12-19T00:00:00.000',
        reminder: false,
      ),
      // الاشتراك نفسه موقوف.
      _sub(
        id: 13,
        label: 'موقوف',
        amount: 60,
        nextDue: '2026-12-20T00:00:00.000',
        enabled: false,
      ),
      // مستحق النهاردة: وقت التذكير عدّى، فمفيش تذكير.
      _sub(
        id: 15,
        label: 'النهاردة',
        amount: 30,
        nextDue: '2026-12-17T00:00:00.000',
      ),
    ], now: now);

    expect(plan.length, 2, reason: 'التزامين بس ليهم تذكير في المستقبل');
    expect(plan.map((PlannedReminder r) => r.subscriptionId).toList(), <int>[
      7,
      9,
    ]);

    // الوقت: الساعة ٩ صباح اليوم اللي قبل الاستحقاق.
    expect(plan.first.at, DateTime(2026, 12, 17, 9));
    expect(plan.last.at, DateTime(2026, 12, 27, 9));

    // المعرّف: واحد لكل التزام ومشتق من رقمه.
    expect(subscriptionReminderId(7), 73007);
    expect(subscriptionReminderId(9), 73009);
    final Set<int> ids = plan
        .map((PlannedReminder r) => subscriptionReminderId(r.subscriptionId))
        .toSet();
    expect(ids.length, plan.length, reason: 'مفيش معرّفين متساويين');

    // النص بيقول الاسم والمبلغ، مش «اشتراكك هيتجدد» وبس.
    expect(plan.first.title, kReminderTitle);
    expect(plan.first.body, contains('نتفليكس'));
    expect(plan.first.body, contains('250'));
  });

  test('الالتزام المستحق بعد أكتر من المهلة مابيتذكرش قبل وقته', () {
    expect(
      reminderTimeFor(
        dueAt: DateTime(2026, 12, 18),
        daysBefore: 1,
        now: DateTime(2026, 12, 17, 8),
      ),
      DateTime(2026, 12, 17, 9),
      reason: 'قبل الساعة ٩ الصبح التذكير لسه جاي',
    );
    expect(
      reminderTimeFor(
        dueAt: DateTime(2026, 12, 18),
        daysBefore: 1,
        now: DateTime(2026, 12, 17, 12),
      ),
      isNull,
      reason: 'وقت التذكير (٩ الصبح) عدّى، فمفيش تذكير فات',
    );
    expect(
      reminderTimeFor(
        dueAt: DateTime(2026, 12, 17),
        daysBefore: 1,
        now: DateTime(2026, 12, 17, 8),
      ),
      isNull,
      reason: 'التذكير كان المفروض امبارح، فمفيش تذكير فات',
    );
    expect(
      reminderTimeFor(
        dueAt: null,
        daysBefore: 1,
        now: DateTime(2026, 12, 17, 8),
      ),
      isNull,
      reason: 'التزام من غير تاريخ استحقاق مابيتذكرش',
    );
  });
}
