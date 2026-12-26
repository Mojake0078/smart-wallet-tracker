// المدخل بيعدي من نفس مسار التسجيل اللي التطبيق بيستخدمه.
//
// اللي بيتحاسب على قاعدة بيانات حقيقية: المدخل الغامض بيتحفظ صف `pending` في
// `sms_review_queue` (نفس جدول رسايل البنك)، والتأكيد بيكتب صف في
// `transactions` ويحرّك رصيد الحساب ويعلّم صف المراجعة `created` — كله في
// ترانزاكشن واحدة، ومفيش دفتر تاني.
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart' show DatabaseService;
import 'package:smart_bank_tracker_egypt/tracks/ingest_b/draft.dart';
import 'package:smart_bank_tracker_egypt/tracks/ingest_b/ingest_store.dart';
import 'package:smart_bank_tracker_egypt/tracks/ingest_b/sentence_parser.dart';
import 'package:smart_bank_tracker_egypt/tracks/ingest_b/voice_quota.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../db_isolation.dart';

final DateTime _now = DateTime(2026, 12, 17, 15, 30);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late DatabaseService db;
  late ReviewQueueSink sink;
  late int accountId;

  setUp(() async {
    db = DatabaseService.instance;
    sink = ReviewQueueSink();
    await db.addAccount(
      bankName: 'CIB',
      accountType: 'debit_card',
      last4: '6520',
      initialBalance: 1000,
    );
    final List<Map<String, dynamic>> accounts = await sink.accounts();
    accountId =
        accounts.firstWhere(
              (Map<String, dynamic> a) => '${a['last4']}' == '6520',
            )['id']
            as int;
  });

  test('المدخل الغامض بيتحفظ في قايمة المراجعة ومش بيتسجل', () async {
    final int reviewId = await sink.queuePending(
      source: IngestSource.voice,
      body: 'صرفت على القهوة',
      at: _now,
    );
    expect(reviewId, greaterThan(0));

    final Database raw = await db.database;
    final List<Map<String, Object?>> review = await raw.query(
      'sms_review_queue',
      where: 'id = ?',
      whereArgs: <Object?>[reviewId],
    );
    expect(review.single['status'], 'pending');
    expect(review.single['sender'], 'تسجيل صوتي');
    expect(review.single['body'], 'صرفت على القهوة');

    final List<Map<String, Object?>> transactions = await raw.query(
      'transactions',
    );
    expect(transactions, isEmpty);
    expect(await sink.pendingCount(), 1);
  });

  test('التأكيد بيكتب معاملة حقيقية ويحرّك الرصيد', () async {
    const String body = 'صرفت ٥٠ على القهوة';
    // القاعدة واحدة لكل الاختبارات في الملف، فالعدد بنقيسه بالفرق مش برقم
    // مطلق: صف تاني من اختبار تاني مش عيب في التسجيل ده.
    final int pendingBefore = await sink.pendingCount();
    final int reviewId = await sink.queuePending(
      source: IngestSource.voice,
      body: body,
      at: _now,
    );
    final IngestDraft draft = parseExpenseSentence(body, now: _now);
    expect(draft.ready, isTrue);

    final int transactionId = await sink.saveConfirmed(
      reviewId: reviewId,
      draft: draft,
      accountId: accountId,
    );
    expect(transactionId, greaterThan(0));

    final Database raw = await db.database;
    final List<Map<String, Object?>> rows = await raw.query(
      'transactions',
      where: 'id = ?',
      whereArgs: <Object?>[transactionId],
    );
    final Map<String, Object?> row = rows.single;
    expect(row['title'], 'القهوة');
    expect(row['amount'], 5000); // piastres
    expect(row['category'], 'coffee');
    expect(row['type'], 'debit');
    expect(row['account_id'], accountId);
    // النص اللي اتقال محفوظ زي ما هو في نفس العمود اللي رسايل البنك بتروحه.
    expect(row['raw_sms'], body);
    expect('${row['dedupe_key']}', startsWith('review|'));

    final List<Map<String, Object?>> accounts = await raw.query(
      'accounts',
      where: 'id = ?',
      whereArgs: <Object?>[accountId],
    );
    expect(accounts.single['balance'], 95000); // piastres

    // صف المراجعة اتعلم إنه اتسجل، فمش بيفضل مستني.
    final List<Map<String, Object?>> review = await raw.query(
      'sms_review_queue',
      where: 'id = ?',
      whereArgs: <Object?>[reviewId],
    );
    expect(review.single['status'], 'created');
    expect(await sink.pendingCount(), pendingBefore);
  });

  test('نفس المدخل ما بيتسجلش مرتين', () async {
    const String body = 'دفعت 75 جنيه في المطعم';
    final int reviewId = await sink.queuePending(
      source: IngestSource.sentence,
      body: body,
      at: _now,
    );
    final IngestDraft draft = parseExpenseSentence(body, now: _now);
    await sink.saveConfirmed(
      reviewId: reviewId,
      draft: draft,
      accountId: accountId,
    );
    await expectLater(
      sink.saveConfirmed(
        reviewId: reviewId,
        draft: draft,
        accountId: accountId,
      ),
      throwsA(isA<StateError>()),
    );
    final Database raw = await db.database;
    final List<Map<String, Object?>> rows = await raw.query(
      'transactions',
      where: 'title = ?',
      whereArgs: <Object?>['المطعم'],
    );
    expect(rows, hasLength(1));
  });

  test(
    'من غير حساب: المعاملة بتتسجل وبتظهر في «معاملات من غير حساب»',
    () async {
      const String body = 'صرفت 30 على التاكسي';
      final int reviewId = await sink.queuePending(
        source: IngestSource.voice,
        body: body,
        at: _now,
      );
      final IngestDraft draft = parseExpenseSentence(body, now: _now);
      final int transactionId = await sink.saveConfirmed(
        reviewId: reviewId,
        draft: draft,
      );
      final Database raw = await db.database;
      final List<Map<String, Object?>> rows = await raw.query(
        'transactions',
        where: 'id = ?',
        whereArgs: <Object?>[transactionId],
      );
      expect(rows.single['account_id'], isNull);
      final List<Map<String, Object?>> accounts = await raw.query(
        'accounts',
        where: 'id = ?',
        whereArgs: <Object?>[accountId],
      );
      // رصيد الحساب ما اتحركش، لأن المستخدم ما ربطش المعاملة بحساب.
      expect(accounts.single['balance'], 100000); // piastres
    },
  );

  test('حصة الصوت بتتخزن في قاعدة التطبيق نفسها', () async {
    final DatabaseMetaStore meta = DatabaseMetaStore();
    const VoiceQuotaStore quota = VoiceQuotaStore(monthlyLimit: 4);
    final VoiceQuota after = await quota.consume(meta, now: _now);
    expect(after.used, 1);
    final VoiceQuota readBack = await quota.read(meta, now: _now);
    expect(readBack.used, 1);
    expect(readBack.month, '2026-12');
  });
}
