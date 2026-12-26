// صفحة الاشتراكات: الخصم المتطابق، وتغيير المبلغ، وتذكير التجديد.
//
// الاختبارات دي بتشتغل على الصفحة لوحدها بمهل بتتحكم فيه، فبتقدر تثبت إيه
// اللي بيتقال للمستخدم في كل حالة إذن من غير جهاز ولا إشعارات حقيقية.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/renewal_notifications.dart';
import 'package:smart_bank_tracker_egypt/subscriptions_page.dart';

final DateTime _now = DateTime(2026, 12, 14, 12);

Map<String, dynamic> _saved({
  int id = 1,
  int reminderEnabled = 0,
  int days = 2,
  String nextDue = '2026-12-20T00:00:00.000',
}) => <String, dynamic>{
  'id': id,
  'merchant_key': 'NETFLIX',
  'label': 'نتفليكس',
  'amount': 165.0,
  'cadence_days': 30,
  'next_due_at': nextDue,
  'enabled': 1,
  'reminder_enabled': reminderEnabled,
  'reminder_days_before': days,
};

Map<String, dynamic> _charge({
  int id = 10,
  int subscriptionId = 1,
  double amount = 165,
  double expected = 165,
  String status = 'matched',
}) => <String, dynamic>{
  'id': id,
  'subscription_id': subscriptionId,
  'transaction_id': 5,
  'amount': amount,
  'expected_amount': expected,
  'status': status,
  'charged_at': '2026-12-06T10:00:00.000',
  'title': 'NETFLIX',
};

Widget _page({
  required List<Map<String, dynamic>> saved,
  Map<int, Map<String, dynamic>> charges = const <int, Map<String, dynamic>>{},
  Future<ReminderToggleResult> Function(int id, bool enabled)? onSetReminder,
  Future<Map<String, dynamic>?> Function(int subscriptionId, int chargeId)?
  onUnlinkCharge,
  Future<void> Function(int id, int days)? onSetReminderDays,
}) => MaterialApp(
  home: SubscriptionsPage(
    suggestions: const <dynamic>[].cast(),
    saved: saved,
    lastCharges: charges,
    now: _now,
    onConfirm: (_) async {},
    onDismiss: (String key) async {},
    onRemoveSaved: (int id) async {},
    onSetReminder: onSetReminder,
    onSetReminderDays: onSetReminderDays,
    onUnlinkCharge: onUnlinkCharge,
  ),
);

void main() {
  testWidgets('تذكير التجديد: إذن مرفوض، المفتاح بيفضل مقفول وبيقول للمستخدم', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _page(
        saved: <Map<String, dynamic>>[_saved()],
        onSetReminder: (int id, bool enabled) async =>
            ReminderToggleResult.denied,
      ),
    );

    await tester.tap(find.byKey(const Key('subs-reminder-1')));
    await tester.pumpAndSettle();

    expect(find.textContaining('التنبيهات مقفولة للتطبيق'), findsOneWidget);
    final Switch toggle = tester.widget<Switch>(
      find.byKey(const Key('subs-reminder-1')),
    );
    expect(
      toggle.value,
      isFalse,
      reason: 'مفيش تذكير اتعمل، فالمفتاح مايفضلش شغال',
    );
  });

  testWidgets('تذكير التجديد: إذن مقبول، المفتاح بيفتح وبيبان عدد الأيام', (
    WidgetTester tester,
  ) async {
    final List<Object?> calls = <Object?>[];
    await tester.pumpWidget(
      _page(
        saved: <Map<String, dynamic>>[_saved()],
        onSetReminder: (int id, bool enabled) async {
          calls.add(<String, dynamic>{'id': id, 'enabled': enabled});
          return ReminderToggleResult.granted;
        },
      ),
    );

    await tester.tap(find.byKey(const Key('subs-reminder-1')));
    await tester.pumpAndSettle();

    expect(calls.single, <String, dynamic>{'id': 1, 'enabled': true});
    final Switch toggle = tester.widget<Switch>(
      find.byKey(const Key('subs-reminder-1')),
    );
    expect(toggle.value, isTrue);
    expect(find.byKey(const Key('subs-reminder-days-1')), findsOneWidget);
  });

  testWidgets('تذكير مفعّل وتاريخ الخصم قريب: بيقول إن مفيش تنبيه متظبط', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _page(
        saved: <Map<String, dynamic>>[
          _saved(reminderEnabled: 1, nextDue: '2026-12-15T00:00:00.000'),
        ],
        onSetReminder: (int id, bool enabled) async =>
            ReminderToggleResult.granted,
      ),
    );

    expect(find.byKey(const Key('subs-reminder-idle-1')), findsOneWidget);
  });

  testWidgets('المبلغ اتغيّر: بيتحذّر منه، و«مش خصم الاشتراك» بيفك الربط', (
    WidgetTester tester,
  ) async {
    int? unlinked;
    await tester.pumpWidget(
      _page(
        saved: <Map<String, dynamic>>[_saved()],
        charges: <int, Map<String, dynamic>>{
          1: _charge(amount: 199, expected: 165, status: 'amount_changed'),
        },
        onUnlinkCharge: (int subscriptionId, int chargeId) async {
          unlinked = chargeId;
          return <String, dynamic>{
            ..._saved(),
            'next_due_at': '2026-12-20T00:00:00.000',
          };
        },
      ),
    );

    expect(find.byKey(const Key('subs-charge-changed-1')), findsOneWidget);
    expect(find.textContaining('المبلغ اتغيّر'), findsOneWidget);

    await tester.tap(find.byKey(const Key('subs-unlink-1')));
    await tester.pumpAndSettle();

    expect(unlinked, 10);
    expect(find.byKey(const Key('subs-charge-changed-1')), findsNothing);
    expect(find.byKey(const Key('subs-charge-none-1')), findsOneWidget);
  });

  testWidgets('خصم متطابق بمبلغه: بيتعرض كدليل من غير تحذير', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _page(
        saved: <Map<String, dynamic>>[_saved()],
        charges: <int, Map<String, dynamic>>{1: _charge()},
      ),
    );

    expect(find.byKey(const Key('subs-charge-1')), findsOneWidget);
    expect(find.byKey(const Key('subs-charge-changed-1')), findsNothing);
  });

  testWidgets('الخصم الجاي اللي فات: بيتكتب إن مفيش رسالة وصلت', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _page(
        saved: <Map<String, dynamic>>[
          _saved(nextDue: '2026-12-01T00:00:00.000'),
        ],
      ),
    );

    expect(find.textContaining('مفيش رسالة وصلت'), findsOneWidget);
  });
}
