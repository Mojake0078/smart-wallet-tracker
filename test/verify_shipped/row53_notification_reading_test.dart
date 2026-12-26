// بند ٥٣ — قراءة إشعارات تطبيقات البنوك.
//
// اللي بيتأكد:
//  - نص إشعار بنك واحد بيتحوّل لصف معاملة واحد، بمبلغه وحسابه الصح، عن طريق
//    نفس الدالة اللي مستمع الإشعارات بيناديها (processIncomingSms).
//  - نفس الإشعار لو وصل تاني مابيسجلش صف تاني.
//  - قرار قراءة الإشعار: إنستاباي بيتقرا، وتطبيقات الرسايل بتتساب للصندوق لما
//    صلاحية الرسايل موجودة، وأي تطبيق تاني مابيتقراش.
//
// ملاحظة مقصودة: القايمة المسموحة في الكود ٤ حزم بس (٣ تطبيقات رسايل +
// إنستاباي) — مفيش ولا حزمة بنك فيها. الاختبار بيثبت اللي الكود بيعمله فعلًا،
// والفرق بينه وبين عنوان البند متسجل في تقرير العيوب.
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../db_isolation.dart';

const String _bankNotification =
    'Your Credit Card ending with 6520 was used for EGP 1,240.50 at '
    'CARREFOUR EGYPT on 10-DEC-2026 18:20. Available credit limit is EGP 48,759.50.';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  final app.DatabaseService db = app.DatabaseService.instance;

  test('إشعار بنك واحد بيسجل حركة واحدة، والتاني المتكرر مابيسجلش', () async {
    await db.clearAllForTesting();
    await db.addAccount(
      bankName: 'CIB',
      accountType: 'credit_card',
      last4: '6520',
      initialBalance: 50000,
    );
    final int accountId = (await db.getAccounts()).first['id'] as int;

    // نفس الطريق اللي مستمع الإشعارات بيمشي فيه.
    final bool first = await db.processIncomingSms(
      'CIB',
      _bankNotification,
      receivedAt: DateTime(2026, 12, 10, 18, 20),
    );
    expect(first, isTrue, reason: 'إشعار بنك لازم يتسجل');

    List<Map<String, dynamic>> rows = await db.getTransactions();
    expect(rows.length, 1);
    expect(rows.single['amount'], closeTo(1240.50, 0.001));
    expect(
      rows.single['account_id'],
      accountId,
      reason: 'الحركة اتعلقت بالكارت اللي رقمه في نص الإشعار',
    );

    // نفس الإشعار تاني (إعادة توصيل أو إشعار مكرر).
    final bool second = await db.processIncomingSms(
      'CIB',
      _bankNotification,
      receivedAt: DateTime(2026, 12, 10, 18, 20),
    );
    expect(second, isFalse, reason: 'المكرر مابيتسجلش');
    rows = await db.getTransactions();
    expect(rows.length, 1, reason: 'صف واحد للإشعار الواحد');
  });

  test('قرار القراءة: إنستاباي بيتقرا، وتطبيقات الرسايل بتتساب للصندوق', () {
    // إنستاباي: مصدره الوحيد إشعاره.
    expect(
      app.NotificationTrackerService.shouldReadNotification(
        'com.egyptianbanks.instapay',
        smsPermissionGranted: true,
      ),
      isTrue,
    );
    expect(
      app.NotificationTrackerService.shouldReadNotification(
        'com.egyptianbanks.instapay',
        smsPermissionGranted: false,
      ),
      isTrue,
    );

    // تطبيق رسايل وصلت منه الرسالة نفسها للصندوق: الإشعار بيتساب.
    for (final String pkg in <String>[
      'com.google.android.apps.messaging',
      'com.samsung.android.messaging',
      'com.android.mms',
    ]) {
      expect(
        app.NotificationTrackerService.shouldReadNotification(
          pkg,
          smsPermissionGranted: true,
        ),
        isFalse,
        reason: '$pkg: الرسالة واصلة من الصندوق، فالإشعار نسخة تانية',
      );
      expect(
        app.NotificationTrackerService.shouldReadNotification(
          pkg,
          smsPermissionGranted: false,
        ),
        isTrue,
        reason: '$pkg: من غير صلاحية الرسايل، الإشعار هو المصدر الوحيد',
      );
    }

    // بره القايمة: مابيتقراش.
    for (final String pkg in <String>[
      'com.whatsapp',
      'com.facebook.katana',
      'com.nbe.mobile',
      'com.cib.mobile',
      'com.banquemisr.mobile',
    ]) {
      expect(
        app.NotificationTrackerService.shouldReadNotification(
          pkg,
          smsPermissionGranted: false,
        ),
        isFalse,
        reason: '$pkg مش في قايمة الحزم المسموحة',
      );
    }
  });
}
