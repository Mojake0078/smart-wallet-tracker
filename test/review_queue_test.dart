// قايمة المراجعة: الرسايل اللي المحلّل رفضها.
//
// الاختبار بيغطي الحاجة اللي المستخدم بيشوفها: الرسالة بتتسجل مرة واحدة،
// بتفضل بنصها زي ما هو، المرفوضة ما ترجعش، والتسجيل بيعمل معاملة حقيقية
// وبيحرّك الرصيد. وآخر حاجة: الصفوف بتفضل موجودة بعد إغلاق القاعدة وفتحها
// من جديد — يعني بعد ما أندرويد يقتل التطبيق.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:smart_bank_tracker_egypt/review_queue.dart';
import 'package:smart_bank_tracker_egypt/sms_inbox.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_isolation.dart';

InboxSms _sms(
  String body, {
  String sender = 'CIB',
  String at = '2026-12-10T18:20:00.000',
}) => InboxSms(
  sender: sender,
  body: body,
  receivedAt: at,
  parts: 1,
  source: 'sms_receiver',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  group('استخراج اللي النص بيقوله', () {
    test('مبلغ وتاريخ واتجاه وآخر ٤ أرقام من رسالة إنجليزية', () {
      final ReviewPrefill prefill = prefillFromReviewMessage(
        'Your card ending with 6520 was charged EGP 1,240.50 at CARREFOUR on 10/12/2026. '
        'If this was not you call 19666.',
      );
      expect(prefill.amount, 1240.50);
      expect(prefill.date, DateTime(2026, 12, 10));
      expect(prefill.type, 'debit');
      expect(prefill.last4, '6520');
      expect(prefill.title, 'CARREFOUR');
    });

    test('الاستلام اتجاهه دخل، والأرقام العربية بتتحوّل', () {
      final ReviewPrefill prefill = prefillFromReviewMessage(
        'تم استلام مبلغ ١٬٢٠٠ جنيه من رقم 01098765432 بتاريخ 10/12/2026',
      );
      expect(prefill.amount, 1200);
      expect(prefill.type, 'credit');
      expect(prefill.date, DateTime(2026, 12, 10));
    });

    test('رسالة من غير مبلغ ما بتخمّنش رقم، والتاريخ بيرجع لوقت الوصول', () {
      final DateTime received = DateTime(2026, 12, 10, 21, 5);
      final ReviewPrefill prefill = prefillFromReviewMessage(
        'عزيزنا العميل، تم تحديث شروط الحساب. للاستفسار 19666.',
        receivedAt: received,
      );
      expect(prefill.amount, isNull);
      expect(prefill.date, received);
      expect(prefill.title, isNull);
    });

    test('تاريخ مستحيل ما بيتصلّحش بالتخمين', () {
      final ReviewPrefill prefill = prefillFromReviewMessage(
        'عملية بمبلغ 500 جم بتاريخ 32/13/2026',
      );
      expect(prefill.date, isNull);
      expect(prefill.amount, 500);
    });

    test('مبلغ أكبر من أي مبلغ واقعي ما بيتاخدش', () {
      final ReviewPrefill prefill = prefillFromReviewMessage(
        'رقم المرجع 1234567890 للاستفسار',
      );
      expect(prefill.amount, isNull);
    });
  });

  group('القايمة في قاعدة البيانات', () {
    late app.DatabaseService db;

    setUp(() async {
      db = await app.DatabaseService.openForTesting();
    });

    tearDown(() async {
      await db.closeForTesting();
    });

    test('نفس الرسالة بتتسجل مرة واحدة مهما اتقرت', () async {
      final InboxSms message = _sms('رسالة مش مفهومة تماماً');
      expect(await db.quarantineRejectedMessages(<InboxSms>[message]), 1);
      // الحفظ التاني بيرجّع 1 كمان: الصف موجود، فالنسخة محفوظة. الرقم ده
      // معناه «النسخة موجودة» مش «اتضاف صف جديد»، وهو اللي بيسمح للطابور
      // يفك الدفعة بعد فشل التأكيد من غير ما يعلّق.
      expect(await db.quarantineRejectedMessages(<InboxSms>[message]), 1);
      expect(await db.pendingReviewCount(), 1);
      final List<Map<String, Object?>> rows = await (await db.database).query(
        'sms_review_queue',
      );
      expect(rows, hasLength(1), reason: 'صف واحد بس للرسالة');
    });

    test('الرسالة بتتحفظ بنصها زي ما وصل، من غير أي تعديل', () async {
      const String body = '  رسالة   فيها مسافات  وأرقام 12345\nوسطر تاني  ';
      await db.quarantineRejectedMessages(<InboxSms>[_sms(body)]);
      final List<ReviewMessage> messages = await db.pendingReviewMessages();
      expect(messages.single.body, body);
      expect(messages.single.sender, 'CIB');
      expect(messages.single.receivedAt, DateTime(2026, 12, 10, 18, 20));
    });

    test('الترتيب: الأحدث الأول', () async {
      await db.quarantineRejectedMessages(<InboxSms>[
        _sms('قديمة', at: '2026-12-01T10:00:00.000'),
        _sms('جديدة', at: '2026-12-09T10:00:00.000'),
      ]);
      final List<ReviewMessage> messages = await db.pendingReviewMessages();
      expect(messages.map((ReviewMessage m) => m.body).toList(), <String>[
        'جديدة',
        'قديمة',
      ]);
    });

    test('الإهمال بيشيلها من القايمة وبيسجّل السبب، وما ترجعش', () async {
      final InboxSms message = _sms('رسالة دعائية');
      await db.quarantineRejectedMessages(<InboxSms>[message]);
      final ReviewMessage row = (await db.pendingReviewMessages()).single;
      await db.dismissReviewMessage(row.id, 'مش رسالة بنكية');

      expect(await db.pendingReviewMessages(), isEmpty);
      expect(await db.pendingReviewCount(), 0);

      // نفس الرسالة بتوصل تاني من الصندوق (الباتش بيفضل على القرص) —
      // ما بترجعش للقايمة.
      // الصف موجود (متشال)، فالنسخة محفوظة، والرسالة مابتترجعش للقايمة.
      expect(await db.quarantineRejectedMessages(<InboxSms>[message]), 1);
      expect(await db.pendingReviewMessages(), isEmpty);
    });

    test('التسجيل بيعمل معاملة بنص الرسالة وبيحرّك الرصيد', () async {
      await db.addAccount(
        bankName: 'CIB',
        accountType: 'debit_card',
        last4: '6520',
        initialBalance: 1000,
      );
      final Map<String, dynamic> account = (await db.getAccounts()).single;
      const String body =
          'Your card ending with 6520 was charged EGP 250.00 at NOON on 10/12/2026';
      await db.quarantineRejectedMessages(<InboxSms>[_sms(body)]);
      final ReviewMessage row = (await db.pendingReviewMessages()).single;

      final int txId = await db.createTransactionFromReviewMessage(
        reviewId: row.id,
        title: 'نون',
        type: 'debit',
        amount: 250,
        category: 'shopping',
        date: DateTime(2026, 12, 10),
        accountId: account['id'] as int,
      );

      final List<Map<String, dynamic>> txs = await db.getTransactions();
      final Map<String, dynamic> tx = txs.firstWhere(
        (Map<String, dynamic> t) => t['id'] == txId,
      );
      expect(tx['raw_sms'], body, reason: 'نص الرسالة بيتنسخ زي ما هو');
      expect(tx['amount'], 250);
      expect(tx['type'], 'debit');
      expect(tx['account_id'], account['id']);
      expect(tx['source_sender'], 'cib');
      // وقت العملية: تاريخ المستخدم + وقت وصول الرسالة.
      expect(
        DateTime.parse(tx['received_at'] as String),
        DateTime(2026, 12, 10, 18, 20),
      );

      expect((await db.getAccounts()).single['balance'], 750);
      expect(await db.pendingReviewCount(), 0);
      expect((await db.pendingReviewMessages()), isEmpty);
    });

    test('نفس الرسالة ما تتسجلش مرتين', () async {
      await db.quarantineRejectedMessages(<InboxSms>[_sms('عملية 100 جم')]);
      final ReviewMessage row = (await db.pendingReviewMessages()).single;
      await db.createTransactionFromReviewMessage(
        reviewId: row.id,
        title: 'عملية',
        type: 'debit',
        amount: 100,
        category: 'other',
        date: DateTime(2026, 12, 10),
      );
      await expectLater(
        db.createTransactionFromReviewMessage(
          reviewId: row.id,
          title: 'عملية',
          type: 'debit',
          amount: 100,
          category: 'other',
          date: DateTime(2026, 12, 10),
        ),
        throwsA(isA<StateError>()),
      );
      expect((await db.getTransactions()).length, 1);
    });

    test('الصفوف بتفضل بعد إغلاق القاعدة وفتحها (موت العملية)', () async {
      final String path = p.join(
        Directory.systemTemp.createTempSync('swt_review_').path,
        'review.db',
      );
      final app.DatabaseService first =
          await app.DatabaseService.openForTesting(path: path);
      await first.quarantineRejectedMessages(<InboxSms>[
        _sms('رسالة قبل الإغلاق'),
      ]);
      final ReviewMessage row = (await first.pendingReviewMessages()).single;
      await first.dismissReviewMessage(row.id, 'مش مهمة');
      await first.quarantineRejectedMessages(<InboxSms>[
        _sms('رسالة لسه مفتوحة'),
      ]);
      await first.closeForTesting();

      final app.DatabaseService second =
          await app.DatabaseService.openForTesting(path: path);
      final List<ReviewMessage> pending = await second.pendingReviewMessages();
      expect(
        pending.single.body,
        'رسالة لسه مفتوحة',
        reason: 'المرفوضة اتشالت والمفتوحة لسه موجودة بعد الفتح من جديد',
      );
      await second.closeForTesting();
    });
  });
}
