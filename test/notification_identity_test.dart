// إشعارين من غير عنوان من نفس الحزمة: صفين، مش صف واحد.
//
// المشكلة: مفتاح الرسالة كان `sender|receivedAt|body`، والحزمة مش جوّاه.
// وإشعارات الحزم اللي مش منسوبة لبنك بتاخد المُرسل من العنوان، فإشعارين من غير
// عنوان بيبقوا `Unknown` والفرق الوحيد بينهم الوقت — ولو نفس اللحظة، بيتحسبوا
// رسالة واحدة. القياس قبل الإصلاح: صف واحد (`rowsSame=1`)، والتاني بيرجع
// `stored=1` من غير ما يكتب حاجة.
//
// الحل: حقل هوية اختياري في `InboxSms`، فاضي افتراضيًا عشان مفاتيح الطابور
// ماتتغيرش، وبيتحط للحزم على شكل `notification:<package>#<notification id>`.
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart';
import 'package:smart_bank_tracker_egypt/sms_inbox.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_isolation.dart';

const String instapay = 'com.egyptianbanks.instapay';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  group('مفتاح الرسالة', () {
    test('الهوية الفاضية مابتغيّرش المفتاح القديم', () {
      const InboxSms plain = InboxSms(
        sender: 'CIB',
        body: 'تم خصم 100.00 جم',
        receivedAt: '2026-12-18T09:30:00.000',
        parts: 1,
        source: 'sms_receiver',
      );
      expect(plain.id, startsWith('CIB|2026-12-18T09:30:00.000|'));
      expect(
        plain.id.split('|').length,
        3,
        reason: 'نفس الشكل القديم بالحرف: مرسل|وقت|نص',
      );
    });

    test('نفس المرسل والوقت والنص بهويتين مختلفتين = مفتاحين', () {
      const InboxSms a = InboxSms(
        sender: 'Unknown',
        body: 'نص واحد',
        receivedAt: '2026-12-18T09:30:00.000',
        parts: 1,
        source: 'notification:$instapay',
        identity: 'notification:$instapay#1',
      );
      const InboxSms b = InboxSms(
        sender: 'Unknown',
        body: 'نص واحد',
        receivedAt: '2026-12-18T09:30:00.000',
        parts: 1,
        source: 'notification:$instapay',
        identity: 'notification:$instapay#2',
      );
      expect(a.id, isNot(b.id));
    });
  });

  group('الإشعارين اللي كانوا بيتلخبطوا', () {
    late DatabaseService db;

    setUp(() async {
      db = await DatabaseService.openForTesting();
    });

    tearDown(() async {
      await db.closeForTesting();
    });

    test(
      'إشعارين بنفس النص ونفس اللحظة ومعرّفين مختلفين = صفين في المراجعة',
      () async {
        final DateTime at = DateTime(2026, 12, 18, 9, 30);
        Future<bool> deliver(int notificationId) =>
            NotificationTrackerService.handleNotification(
              instapay,
              title: null,
              content: 'رسالة مش مقروءة ممكن تكون فلوس',
              notificationId: notificationId,
              capturedAt: at,
              smsPermissionGranted: true,
              save: (String sender, String body) => db.importSms(sender, body),
              quarantine: db.quarantineRejectedMessages,
            );

        await deliver(1);
        await deliver(2);

        final Database raw = await db.database;
        final List<Map<String, Object?>> rows = await raw.query(
          'sms_review_queue',
        );
        expect(
          rows,
          hasLength(2),
          reason: 'ده اللي كان بيطلع صف واحد (rowsSame=1) قبل الإصلاح',
        );
        expect(
          rows.map((Map<String, Object?> r) => r['message_key']).toSet(),
          hasLength(2),
        );
      },
    );

    test('نفس معرّف الإشعار مرتين لسه صف واحد', () async {
      final DateTime at = DateTime(2026, 12, 18, 9, 30);
      Future<bool> deliver() => NotificationTrackerService.handleNotification(
        instapay,
        title: null,
        content: 'رسالة مش مقروءة ممكن تكون فلوس',
        notificationId: 7,
        capturedAt: at,
        smsPermissionGranted: true,
        save: (String sender, String body) => db.importSms(sender, body),
        quarantine: db.quarantineRejectedMessages,
      );

      await deliver();
      await deliver();

      final Database raw = await db.database;
      expect(
        await raw.query('sms_review_queue'),
        hasLength(1),
        reason: 'نفس الإشعار مش رسالتين',
      );
    });

    test(
      'الطابور نفسه زي ما هو: رسالتين بنفس المرسل والوقت والنص = صف واحد',
      () async {
        const InboxSms sms = InboxSms(
          sender: 'CIB',
          body: 'تم خصم 100.00 جم من بطاقتك',
          receivedAt: '2026-12-18T09:30:00.000',
          parts: 1,
          source: 'sms_receiver',
        );
        expect(await db.quarantineRejectedMessages(<InboxSms>[sms]), 1);
        expect(
          await db.quarantineRejectedMessages(<InboxSms>[sms]),
          1,
          reason: 'الموجود بيتحسب محفوظ، ومفيش صف تاني',
        );
        final Database raw = await db.database;
        expect(await raw.query('sms_review_queue'), hasLength(1));
      },
    );
  });
}
