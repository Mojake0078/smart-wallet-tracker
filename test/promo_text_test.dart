// الإعلان مش معاملة: النص اللي فيه نسبة أو «بحد أقصى» أو كلمة عرض بيتقفل.
//
// الأشكال هنا حقيقية مش مخترعة: سطر كارفور اللي صاحب المشروع لقاه (نسبة اتقرت مبلغ
// واتسجل 20 جنيه)، خصم حقيقي لازم يفضل يتسجل، دخل حقيقي، كود تحقق فيه مبلغ،
// وعرض بنسبة من غير عملة.
//
// الضمانة: «خصم» لوحدها مش علامة عرض. «تم خصم 250 جم من حسابك» خصم حقيقي.
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart';
import 'package:smart_bank_tracker_egypt/promo_text.dart';
import 'package:smart_bank_tracker_egypt/sms_inbox.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_isolation.dart';

/// سطر كارفور اللي صاحب المشروع لقاه.
const String carrefourPromo = 'خصم 20% بحد أقصى 500 جم عند الشراء من كارفور';

/// خصم حقيقي — لازم يتسجل.
const String realDebit = 'تم خصم 250 جم من حسابك';

/// دخل حقيقي.
const String realCredit = 'تم إيداع مبلغ 3,000.00 جم في حسابك';

/// كود تحقق فيه مبلغ.
const String otpWithAmount =
    'رمز التحقق 123456 لخصم مبلغ 100.00 جم من بطاقتك ***4512 لدى CARREFOUR';

/// عرض بنسبة من غير عملة.
const String percentOnlyPromo = 'وفر 20% على أول عملية';

/// خصم حقيقي مكتوب معاه كود خصم: فعل الحركة («تم خصم») بيغلب علامة الكوبون.
const String debitWithCoupon = 'تم خصم 250 جم من حسابك باستخدام كود خصم';

/// كوبون فيه مبلغ صريح ومن غير فعل حركة: إعلان، بيتقفل.
const String couponWithAmount = 'كوبون خصم 100 جم على أول عملية';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  group('التصنيف', () {
    test('الإعلانات بتتقفل', () {
      expect(classifyPromotional(carrefourPromo), PromoVerdict.promotional);
      expect(classifyPromotional(percentOnlyPromo), PromoVerdict.promotional);
      expect(
        classifyPromotional('عرض جديد من البنك'),
        PromoVerdict.promotional,
      );
      expect(
        classifyPromotional('استفد من مزايا الباقة'),
        PromoVerdict.promotional,
      );
      expect(
        classifyPromotional(couponWithAmount),
        PromoVerdict.promotional,
        reason: 'كوبون + مبلغ صريح: بيتقفل',
      );
      expect(
        classifyPromotional('قسيمة 200 جم هدية'),
        PromoVerdict.promotional,
        reason: 'قسيمة = كوبون',
      );
    });

    test('الخصم الحقيقي مش إعلان', () {
      expect(classifyPromotional(realDebit), PromoVerdict.money);
      expect(classifyPromotional(realCredit), PromoVerdict.money);
      expect(
        classifyPromotional(debitWithCoupon),
        PromoVerdict.money,
        reason: '«تم خصم» فعل حركة، فبيغلب علامة الكوبون',
      );
      expect(
        classifyPromotional(couponWithAmount),
        PromoVerdict.promotional,
        reason: 'كوبون فيه مبلغ ومن غير فعل حركة = إعلان، بيتقفل',
      );
      expect(
        classifyPromotional(otpWithAmount),
        PromoVerdict.money,
        reason: 'التصنيف بيقول مبلغ؛ اللي بيقفله قايمة الكلمات',
      );
    });

    test('نص مالوش علامة = السلوك القديم', () {
      expect(classifyPromotional('رسالة من البنك'), PromoVerdict.unclear);
      expect(
        classifyPromotional('تم تحديث بيانات حسابك'),
        PromoVerdict.unclear,
      );
    });

    test('«خصم» لوحدها مش كلمة عرض', () {
      expect(
        classifyPromotional('خصم 250 جم من حسابك'),
        PromoVerdict.unclear,
        reason: 'مفيش علامة عرض ومفيش فعل حركة: القاعدة ٣، والمسار لسه بيسجلها',
      );
      expect(
        classifyPromotional('تم خصم 250 جم من حسابك'),
        PromoVerdict.money,
        reason: 'لو «خصم» كانت علامة عرض كنا هنرمي خصومات حقيقية',
      );
      expect(
        classifyPromotional('تم خصم رسوم الخدمة'),
        PromoVerdict.unclear,
        reason: 'مفيش مبلغ صريح ومفيش علامة عرض: القاعدة ٣',
      );
    });
  });

  group('المسار الحقيقي: إيه اللي بيتسجل', () {
    late DatabaseService db;

    setUp(() async {
      db = await DatabaseService.openForTesting();
    });

    tearDown(() async {
      await db.closeForTesting();
    });

    Future<InboxImportOutcome> deliver(String body, {String sender = 'CIB'}) =>
        db.importSms(sender, body, receivedAt: DateTime(2026, 12, 18, 10, 0));

    Future<List<Map<String, Object?>>> queue() async =>
        (await (await db.database).query('sms_review_queue'));

    test(
      'سطر كارفور: مابيتسجلش، وبيتحفظ «ignored» ومش في قايمة المراجعة',
      () async {
        final InboxImportOutcome outcome = await deliver(carrefourPromo);
        expect(outcome, InboxImportOutcome.rejected);
        expect(
          await db.getTransactions(),
          isEmpty,
          reason: 'مافيش مصروف 20 جنيه من نسبة خصم',
        );

        await db.quarantineRejectedMessages(<InboxSms>[
          InboxSms(
            sender: 'CIB',
            body: carrefourPromo,
            receivedAt: '2026-12-18T10:00:00.000',
            parts: 1,
            source: 'notification:com.cibeg.ddc1.digitalbanking.live',
          ),
        ]);
        final List<Map<String, Object?>> rows = await queue();
        expect(rows, hasLength(1), reason: 'نسخة موجودة');
        expect(rows.single['status'], 'ignored');
        expect(
          await db.pendingReviewCount(),
          0,
          reason: 'الإعلان مابيزحمش قايمة المراجعة',
        );
      },
    );

    test('«خصم 250 جم» من غير فعل حركة لسه بيتسجل', () async {
      expect(
        await deliver('خصم 250 جم من حسابك'),
        InboxImportOutcome.saved,
        reason: 'القاعدة ٣: سلوك النهاردة بالحرف',
      );
      expect((await db.getTransactions()).single['amount'], 250.0);
    });

    test('خصم حقيقي لسه بيتسجل', () async {
      final InboxImportOutcome outcome = await deliver(realDebit);
      expect(outcome, InboxImportOutcome.saved);
      final List<Map<String, dynamic>> rows = await db.getTransactions();
      expect(rows, hasLength(1));
      expect(rows.single['amount'], 250.0);
      expect(rows.single['type'], 'debit');
      expect(await queue(), isEmpty);
    });

    test('دخل حقيقي لسه بيتسجل', () async {
      final InboxImportOutcome outcome = await deliver(realCredit);
      expect(outcome, InboxImportOutcome.saved);
      final Map<String, dynamic> row = (await db.getTransactions()).single;
      expect(row['amount'], 3000.0);
      expect(row['type'], 'credit');
    });

    test('كود تحقق فيه مبلغ: بيتقفل ومابيتسجلش، وبيتحفظ ignored', () async {
      final InboxImportOutcome outcome = await deliver(otpWithAmount);
      expect(outcome, InboxImportOutcome.rejected);
      expect(await db.getTransactions(), isEmpty);

      await db.quarantineRejectedMessages(<InboxSms>[
        InboxSms(
          sender: 'CIB',
          body: otpWithAmount,
          receivedAt: '2026-12-18T10:00:00.000',
          parts: 1,
          source: 'sms_receiver',
        ),
      ]);
      expect((await queue()).single['status'], 'ignored');
    });

    test('عرض بنسبة من غير عملة: مابيتسجلش', () async {
      expect(await deliver(percentOnlyPromo), InboxImportOutcome.rejected);
      expect(await db.getTransactions(), isEmpty);
    });

    test('كوبون فيه مبلغ: مابيتسجلش، وبيتحفظ ignored', () async {
      expect(await deliver(couponWithAmount), InboxImportOutcome.rejected);
      expect(await db.getTransactions(), isEmpty);
      await db.quarantineRejectedMessages(<InboxSms>[
        InboxSms(
          sender: 'CIB',
          body: couponWithAmount,
          receivedAt: '2026-12-18T10:00:00.000',
          parts: 1,
          source: 'sms_receiver',
        ),
      ]);
      expect((await queue()).single['status'], 'ignored');
    });

    test('خصم حقيقي معاه كود خصم: بيتسجل (القاعدة ١ بتغلب)', () async {
      expect(await deliver(debitWithCoupon), InboxImportOutcome.saved);
      expect((await db.getTransactions()).single['amount'], 250.0);
    });
  });
}
