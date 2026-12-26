// إشعار بنك المحلّل رفضه: لازم تبقى له نسخة قبل ما المسار يرجّع false.
//
// المشكلة اللي الملف ده بيقفلها: المستمع كان بينادي `processIncomingSms` اللي
// بترجّع bool (`outcome == saved`)، فالإشعار اللي المحلّل رفضه كان بيرجع false
// ويتشال من غير أي نسخة: مفيش معاملة، ومفيش صف في `sms_review_queue`. والإشعار
// مش ملف على الجهاز زي طابور الرسايل، فمفيش نسخة تانية أصلاً.
//
// الاختبارات بتمشي المسار الحقيقي: `handleNotification` مع
// `DatabaseService.importSms` و`quarantineRejectedMessages` الحقيقيين على قاعدة
// في الذاكرة. مفيش bool seam ومفيش مخزن مزيّف.
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart';
import 'package:smart_bank_tracker_egypt/sms_inbox.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_isolation.dart';

/// إشعار فيه مبلغ حقيقي وكلمة بتمنع الاستيراد («رمز التحقق»).
const String otpWithAmount =
    'رمز التحقق 123456 لخصم مبلغ 100.00 جم من بطاقتك ***4512 لدى CARREFOUR';

/// إشعار مش مقروء ومفيهوش كلمة مانعة: المحلّل بيرجّع null، والرسالة لسه ممكن
/// تكون فلوس.
const String unreadable = 'مرحبا بيك، شكرا لاستخدامك خدمتنا';

String bankNotificationBody(int amount) =>
    'تم خصم مبلغ $amount.00 جم من بطاقتك ***1234 لدى CARREFOUR. '
    'رصيدك الحالي 9,000.00 جم';

const String instapay = 'com.egyptianbanks.instapay';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  group('إشعار مرفوض', () {
    late DatabaseService db;

    setUp(() async {
      db = await DatabaseService.openForTesting();
    });

    tearDown(() async {
      await db.closeForTesting();
    });

    Future<bool> deliver(
      String body, {
      String package = instapay,
      String title = 'InstaPay',
      DateTime? at,
    }) => NotificationTrackerService.handleNotification(
      package,
      title: title,
      content: body,
      capturedAt: at,
      smsPermissionGranted: true,
      save: (String sender, String message) => db.importSms(sender, message),
      quarantine: db.quarantineRejectedMessages,
    );

    test(
      'كلمة مانعة: الإشعار بيتحفظ «ignored» قبل ما المسار يرجّع false',
      () async {
        final DateTime at = DateTime(2026, 12, 18, 9, 30);
        final bool saved = await deliver(otpWithAmount, at: at);

        expect(saved, isFalse, reason: 'المحلّل رفضه، فمفيش معاملة');
        expect(await db.getTransactions(), isEmpty);

        final Database raw = await db.database;
        final List<Map<String, Object?>> rows = await raw.query(
          'sms_review_queue',
        );
        expect(rows, hasLength(1), reason: 'نسخة واحدة قبل ما الإشعار يتساب');
        expect(
          rows.single['body'],
          otpWithAmount,
          reason: 'النص زي ما وصل بالحرف',
        );
        expect(
          rows.single['status'],
          'ignored',
          reason: 'مش فلوس، بس نسخة موجودة ومابتزحمش قايمة المراجعة',
        );
        expect(rows.single['sender'], 'InstaPay');
        expect(
          rows.single['received_at'],
          at.toIso8601String(),
          reason: 'وقت الالتقاط بيتحفظ في صف المراجعة',
        );
        expect(await db.pendingReviewCount(), 0);
      },
    );

    test('نص مش مقروء من غير كلمة مانعة: بيتحفظ «pending» للمراجعة', () async {
      final bool saved = await deliver(unreadable);

      expect(saved, isFalse);
      expect(await db.getTransactions(), isEmpty);

      final Database raw = await db.database;
      final List<Map<String, Object?>> rows = await raw.query(
        'sms_review_queue',
      );
      expect(rows, hasLength(1));
      expect(rows.single['body'], unreadable);
      expect(
        rows.single['status'],
        'pending',
        reason: 'لسه ممكن تكون فلوس، فبتظهر في المراجعة',
      );
      expect(await db.pendingReviewCount(), 1);
    });

    test('نفس الإشعار المرفوض مرتين بيسيب صف واحد', () async {
      final DateTime at = DateTime(2026, 12, 18, 9, 30);
      await deliver(otpWithAmount, at: at);
      await deliver(otpWithAmount, at: at);

      final Database raw = await db.database;
      expect(
        await raw.query('sms_review_queue'),
        hasLength(1),
        reason: 'المفتاح واحد، فالنسخة واحدة',
      );
    });

    test('إشعار اتسجل عادي مابيعملش صف مراجعة', () async {
      final bool saved = await deliver(bankNotificationBody(250));

      expect(saved, isTrue);
      expect((await db.getTransactions()).length, 1);
      final Database raw = await db.database;
      expect(
        await raw.query('sms_review_queue'),
        isEmpty,
        reason: 'المراجعة للمرفوض بس',
      );
    });

    test(
      'إشعار متكرر (duplicate) مابيتحسبش مرفوض ومابيعملش صف مراجعة',
      () async {
        await deliver(bankNotificationBody(250));
        final bool second = await deliver(bankNotificationBody(250));

        expect(second, isFalse, reason: 'مفيش معاملة جديدة');
        expect((await db.getTransactions()).length, 1);
        final Database raw = await db.database;
        expect(
          await raw.query('sms_review_queue'),
          isEmpty,
          reason: 'التكرار مش رفض: نسخة الرسالة موجودة في المعاملة',
        );
      },
    );

    test('وقت الالتقاط مابيوصلش لتاريخ المعاملة', () async {
      // لو الوقت دخل importSms، كان غلب تاريخ النص وده تغيير في سلوك
      // المعاملة. المفروض يفضل في صف المراجعة بس.
      await deliver(bankNotificationBody(300), at: DateTime(2020, 1, 1, 0, 0));
      final Map<String, dynamic> row = (await db.getTransactions()).single;
      expect(
        '${row['received_at']}',
        isNot(startsWith('2020-01-01')),
        reason: 'تاريخ المعاملة زي ما كان قبل الإصلاح',
      );
    });

    test('المحفظة اللي إشعارها مالوش مبلغ مابتوصلش للمحلّل', () async {
      bool called = false;
      final bool saved = await NotificationTrackerService.handleNotification(
        'com.emeint.android.myservices',
        title: 'Vodafone Cash',
        content: 'خصم 20% على أول عملية',
        smsPermissionGranted: true,
        save: (String sender, String body) async {
          called = true;
          return InboxImportOutcome.saved;
        },
      );
      expect(saved, isFalse);
      expect(called, isFalse, reason: 'مايتقراش أصلًا، مش يتقرا ويتفلتر');
    });
  });
}
