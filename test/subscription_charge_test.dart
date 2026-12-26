// الخصم بيتسجل في القاعدة كخصم اشتراك: مرة واحدة، ومربوط بالاشتراك،
// وتاريخ الخصم الجاي بيتحرك معاه.
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart';
import 'package:smart_bank_tracker_egypt/merchant_rules.dart';
import 'package:smart_bank_tracker_egypt/subscriptions.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_isolation.dart';

const String kNetflix = 'تم خصم مبلغ 165.00 جم من بطاقتك ***6520 لدى NETFLIX.';
const String kNetflixRaised =
    'تم خصم مبلغ 199.00 جم من بطاقتك ***6520 لدى NETFLIX.';
const String kSpotify = 'تم خصم مبلغ 79.00 جم من بطاقتك ***6520 لدى SPOTIFY.';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late DatabaseService db;

  setUp(() async {
    db = await DatabaseService.openForTesting();
    await db.createAccount(
      bankName: 'CIB',
      accountType: 'bank_account',
      last4: '6520',
      initialBalance: 10000,
    );
  });

  tearDown(() async {
    await db.closeForTesting();
  });

  Future<int> confirmNetflix({double amount = 165}) async {
    await db.saveSubscription(
      SubscriptionSuggestion(
        merchantKey: ruleKeyFor('NETFLIX')!,
        label: 'NETFLIX',
        amount: amount,
        occurrences: 3,
        lastChargedAt: DateTime(2026, 11, 5),
        nextExpectedAt: DateTime(2026, 12, 5),
      ),
    );
    return ((await db.savedSubscriptions()).single['id'] as num).toInt();
  }

  Future<int> chargeCount(int subscriptionId) async {
    final raw = await db.database;
    final List<Map<String, Object?>> rows = await raw.rawQuery(
      'SELECT COUNT(*) AS c FROM subscription_charges WHERE subscription_id = ?',
      <Object?>[subscriptionId],
    );
    return (rows.first['c'] as int?) ?? 0;
  }

  test('رسالة خصم الاشتراك بتربط بالاشتراك وبتقدّم تاريخه', () async {
    final int id = await confirmNetflix();

    final bool saved = await db.processIncomingSms(
      'CIB',
      kNetflix,
      receivedAt: DateTime(2026, 12, 6, 10),
    );

    expect(saved, isTrue);
    final Map<int, Map<String, dynamic>> charges = await db
        .lastSubscriptionCharges();
    expect(charges[id], isNotNull);
    expect(charges[id]!['status'], 'matched');
    expect((charges[id]!['amount'] as num).toDouble(), 165);
    expect(charges[id]!['title'], contains('NETFLIX'));

    final Map<String, dynamic> row = (await db.savedSubscriptions()).single;
    expect(
      row['next_due_at'],
      startsWith('2027-01-05'),
      reason: '٦ ديسمبر + ٣٠ يوم',
    );
  });

  test('نفس الرسالة مرتين: خصم واحد بس', () async {
    final int id = await confirmNetflix();
    await db.processIncomingSms(
      'CIB',
      kNetflix,
      receivedAt: DateTime(2026, 12, 6, 10),
    );
    final bool second = await db.processIncomingSms(
      'CIB',
      kNetflix,
      receivedAt: DateTime(2026, 12, 6, 10),
    );

    expect(second, isFalse, reason: 'الرسالة التانية مكررة');
    expect(await chargeCount(id), 1);
  });

  test(
    'مبلغ اتغيّر: بيتسجل وبيتعلم، ومبلغ الاشتراك مابيتغيّرش لوحده',
    () async {
      final int id = await confirmNetflix();

      await db.processIncomingSms(
        'CIB',
        kNetflixRaised,
        receivedAt: DateTime(2026, 12, 6, 10),
      );

      final Map<String, dynamic> charge = (await db
          .lastSubscriptionCharges())[id]!;
      expect(charge['status'], 'amount_changed');
      expect((charge['expected_amount'] as num).toDouble(), 165);
      expect((charge['amount'] as num).toDouble(), 199);
      expect(
        ((await db.savedSubscriptions()).single['amount'] as num).toDouble(),
        165,
        reason: 'الاشتراك بيفضل على مبلغه لحد ما المستخدم يقول غير كده',
      );
    },
  );

  test('متجر تاني مالوش اشتراك: مفيش ربط', () async {
    final int id = await confirmNetflix();

    await db.processIncomingSms(
      'CIB',
      kSpotify,
      receivedAt: DateTime(2026, 12, 6, 10),
    );

    expect((await db.lastSubscriptionCharges())[id], isNull);
    expect(await chargeCount(id), 0);
  });

  test('التثبيت بيربط الخصومات اللي في السجل قبل كده', () async {
    // الخصومات وصلت قبل ما المستخدم يثبت الاشتراك.
    await db.processIncomingSms(
      'CIB',
      kNetflix,
      receivedAt: DateTime(2026, 10, 6, 10),
    );
    await db.processIncomingSms(
      'CIB',
      kNetflix,
      receivedAt: DateTime(2026, 11, 6, 10),
    );

    final int id = await confirmNetflix();

    expect(await chargeCount(id), 2);
    final Map<String, dynamic> row = (await db.savedSubscriptions()).single;
    expect(
      row['next_due_at'],
      startsWith('2026-12-06'),
      reason: 'آخر خصم ٦ نوفمبر + ٣٠ يوم',
    );
  });

  test('«مش خصم الاشتراك» بيرجّع تاريخ الخصم الجاي', () async {
    final int id = await confirmNetflix();
    await db.processIncomingSms(
      'CIB',
      kNetflix,
      receivedAt: DateTime(2026, 11, 6, 10),
    );
    await db.processIncomingSms(
      'CIB',
      kNetflix,
      receivedAt: DateTime(2026, 12, 6, 10),
    );
    expect(
      (await db.savedSubscriptions()).single['next_due_at'],
      startsWith('2027-01-05'),
    );

    final int chargeId = (await db.lastSubscriptionCharges())[id]!['id'] as int;
    await db.unlinkSubscriptionCharge(chargeId);

    expect(await chargeCount(id), 1);
    expect(
      (await db.savedSubscriptions()).single['next_due_at'],
      startsWith('2026-12-06'),
      reason: 'الخصم اللي اتشال مايفضلش هو اللي محدد الجاي',
    );
  });

  test('الاشتراك الموقوف مابيتربطش عليه خصم جديد', () async {
    final int id = await confirmNetflix();
    await db.setSubscriptionEnabled(id, false);

    await db.processIncomingSms(
      'CIB',
      kNetflix,
      receivedAt: DateTime(2026, 12, 6, 10),
    );

    expect(await chargeCount(id), 0);
  });

  test('حذف الاشتراك بيشيل خصوماته', () async {
    final int id = await confirmNetflix();
    await db.processIncomingSms(
      'CIB',
      kNetflix,
      receivedAt: DateTime(2026, 12, 6, 10),
    );
    expect(await chargeCount(id), 1);

    await db.deleteSavedSubscription(id);

    expect(await chargeCount(id), 0);
    expect(await db.savedSubscriptions(), isEmpty);
  });

  test('تذكير الاشتراك بيتخزن ويتقرا', () async {
    final int id = await confirmNetflix();
    Map<String, dynamic> row = (await db.savedSubscriptions()).single;
    expect(
      (row['reminder_enabled'] as num).toInt(),
      0,
      reason: 'افتراضياً مقفول: محدش بيفاجأ بتنبهات ماطلبهاش',
    );

    await db.setSubscriptionReminder(id, enabled: true);
    row = (await db.savedSubscriptions()).single;
    expect((row['reminder_enabled'] as num).toInt(), 1);
    expect((row['reminder_days_before'] as num).toInt(), 2);

    await db.setSubscriptionReminder(id, daysBefore: 7);
    row = (await db.savedSubscriptions()).single;
    expect((row['reminder_days_before'] as num).toInt(), 7);
    expect(
      (row['reminder_enabled'] as num).toInt(),
      1,
      reason: 'تغيير الأيام مابيقفلش التذكير',
    );
  });
}
