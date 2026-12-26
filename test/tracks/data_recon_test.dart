/// جرد الحساب: الحكم على الفرق، واللي الجرد مش عارفه، والدفتر والتذكير.
///
/// أهم اختبار هنا: الفرق مابيتقفلش لوحده. الصورة بتتسجّل برقمها، ورصيد
/// الحساب في التطبيق مابيتغيّرش، والفرق بيتقال مع اللي الجرد مش عارفه.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/tracks/data/recon.dart';

import 'data_fixture.dart';

class _MemoryMetaStore implements OraMetaStore {
  final Map<String, String> values = <String, String>{};

  @override
  Future<String?> readMeta(String key) async => values[key];

  @override
  Future<void> writeMeta(String key, String value) async => values[key] = value;
}

Map<String, dynamic> _account() => oraFixtureAccounts().first;

void main() {
  group('صورة الجرد', () {
    test('الرصيدين متفقين: الحكم مطابق والكلام بيقول إنه مش إثبات', () {
      final OraReconEntry entry = buildOraReconEntry(
        account: _account(),
        transactions: oraFixtureTransactions(),
        at: oraTestNow(),
        statementBalance: 9700,
      );
      expect(entry.verdict, OraReconVerdict.matched);
      expect(entry.difference, closeTo(0, 0.0001));
      expect(
        entry.unknowns.any((String line) => line.contains('متفقين')),
        isTrue,
      );
      expect(
        entry.unknowns.any((String line) => line.contains('ضايعة')),
        isTrue,
      );
    });

    test('في فرق: الحكم فرق، والفرق متسجل، ومفيش أي تعديل على الرصيد', () {
      final OraReconEntry entry = buildOraReconEntry(
        account: _account(),
        transactions: oraFixtureTransactions(),
        at: oraTestNow(),
        statementBalance: 9675.50,
      );
      expect(entry.verdict, OraReconVerdict.difference);
      expect(entry.difference, closeTo(-24.50, 0.0001));
      // رصيد التطبيق زي ما هو: الجرد بيسجّل ومابيعدّلش.
      expect(entry.appBalance, 9700);
      expect(
        entry.unknowns.any((String line) => line.contains('مش متفسّر')),
        isTrue,
        reason: 'الفرق لازم يتقال إنه مش معروف سببه',
      );
      expect(
        entry.unknowns.any((String line) => line.contains('مابيعدّلش الرصيد')),
        isTrue,
      );
      expect(entry.summaryAr, contains('24.50'));
    });

    test('من غير رصيد كشف: الحكم «مش معروف» ومفيش فرق متخيّل', () {
      final OraReconEntry entry = buildOraReconEntry(
        account: _account(),
        transactions: oraFixtureTransactions(),
        at: oraTestNow(),
      );
      expect(entry.verdict, OraReconVerdict.unknown);
      expect(entry.difference, isNull);
      expect(
        entry.unknowns.any((String line) => line.contains('مفيش رصيد كشف')),
        isTrue,
      );
    });

    test('الحساب اللي مالوش حركات بيتقال عليه كده', () {
      final OraReconEntry entry = buildOraReconEntry(
        account: <String, dynamic>{
          'id': 9,
          'bank_name': 'CIB',
          'last4': '1111',
          'balance': 500.0,
          'account_type': 'bank_savings',
        },
        transactions: oraFixtureTransactions(),
        at: oraTestNow(),
        statementBalance: 400,
      );
      expect(entry.transactionCount, 0);
      expect(
        entry.unknowns.any((String line) => line.contains('مفيش حركات مسجّلة')),
        isTrue,
      );
      expect(entry.verdict, OraReconVerdict.difference);
    });

    test('الجرد بيعد الحركات ويحط حدود التغطية', () {
      final OraReconEntry entry = buildOraReconEntry(
        account: _account(),
        transactions: oraFixtureTransactions(),
        at: oraTestNow(),
        statementBalance: 9700,
      );
      // الجرد بيغطي كل تاريخ الحساب مش شهر واحد: 1، 2، 3، 5، 6، 8، 9،
      // والحركة اللي من غير تاريخ مش محسوبة.
      expect(entry.transactionCount, 7);
      expect(entry.firstAt, DateTime(2026, 11, 20, 13));
      expect(entry.lastAt, DateTime(2026, 12, 15, 8));
      expect(
        entry.unknowns.any((String line) => line.contains('بيغطي الحركات')),
        isTrue,
      );
    });
  });

  group('دفتر الجرد', () {
    test('الكتابة والقراءة بترجّع نفس الصور بنفس الترتيب', () async {
      final _MemoryMetaStore meta = _MemoryMetaStore();
      final OraReconStore store = OraReconStore(meta);
      final OraReconEntry first = buildOraReconEntry(
        account: _account(),
        transactions: oraFixtureTransactions(),
        at: DateTime(2026, 12, 1, 9),
        statementBalance: 9700,
      );
      final OraReconEntry second = buildOraReconEntry(
        account: _account(),
        transactions: oraFixtureTransactions(),
        at: DateTime(2026, 12, 8, 9),
        statementBalance: 9600,
        note: 'رسوم بنك',
      );
      await store.add(first);
      final OraReconJournal journal = await store.add(second);
      expect(journal.entries.length, 2);
      expect(journal.entries.first.at, DateTime(2026, 12, 8, 9));
      expect(journal.entries.first.note, 'رسوم بنك');

      final OraReconJournal reloaded = await OraReconStore(meta).load();
      expect(reloaded.entries.length, 2);
      expect(reloaded.entries.first.statementBalance, 9600);
      expect(reloaded.entries.first.unknowns.isNotEmpty, isTrue);
    });

    test('مفتاح الدفتر ثابت ومش بيتغيّر', () {
      expect(kOraReconMetaKey, 'ora.data.recon.v1');
    });

    test('دفتر تالف بيفتح فاضي بدل ما يوقف الشاشة', () {
      final OraReconJournal journal = OraReconJournal.fromJson('{مش JSON');
      expect(journal.entries, isEmpty);
      expect(journal.cadence, OraReconCadence.weekly);
    });

    test('التذكير الأسبوعي: مستحق بعد 7 أيام، ومش مستحق قبله', () {
      final OraReconJournal journal = OraReconJournal(
        entries: <OraReconEntry>[
          buildOraReconEntry(
            account: _account(),
            transactions: oraFixtureTransactions(),
            at: DateTime(2026, 12, 10, 9),
          ),
        ],
      );
      expect(journal.isDue(DateTime(2026, 12, 14)), isFalse);
      expect(journal.isDue(DateTime(2026, 12, 17)), isTrue);
      expect(journal.daysSinceLast(DateTime(2026, 12, 17)), 7);
      expect(journal.nextDue(DateTime(2026, 12, 17)), DateTime(2026, 12, 17));
    });

    test('التذكير الشهري والتذكير المقفول', () {
      final OraReconJournal monthly = OraReconJournal(
        cadence: OraReconCadence.monthly,
        entries: <OraReconEntry>[
          buildOraReconEntry(
            account: _account(),
            transactions: oraFixtureTransactions(),
            at: DateTime(2026, 11, 20, 9),
          ),
        ],
      );
      expect(monthly.isDue(DateTime(2026, 12, 10)), isFalse);
      expect(monthly.isDue(DateTime(2026, 12, 20)), isTrue);

      final OraReconJournal off = OraReconJournal(
        cadence: OraReconCadence.off,
        entries: monthly.entries,
      );
      expect(off.isDue(DateTime(2027, 6, 1)), isFalse);
      expect(off.nextDue(DateTime(2027, 6, 1)), isNull);
    });

    test('أول مرة: مفيش صور يعني الجرد مستحق', () {
      expect(const OraReconJournal().isDue(oraTestNow()), isTrue);
      expect(const OraReconJournal().daysSinceLast(oraTestNow()), isNull);
    });

    test('السقف بيمنع الدفتر إنه يكبر من غير حد', () async {
      final OraReconStore store = OraReconStore(_MemoryMetaStore());
      for (int i = 0; i < 5; i++) {
        await store.add(
          buildOraReconEntry(
            account: _account(),
            transactions: oraFixtureTransactions(),
            at: DateTime(2026, 12, 1, 9).add(Duration(days: i)),
          ),
        );
      }
      final OraReconJournal journal = await store.load();
      expect(journal.entries.length, 5);
      expect(kOraReconMaxEntries, greaterThan(100));
    });

    test('تغيير التذكير بيتحفظ', () async {
      final _MemoryMetaStore meta = _MemoryMetaStore();
      final OraReconStore store = OraReconStore(meta);
      final OraReconJournal journal = await store.setCadence(
        OraReconCadence.monthly,
      );
      expect(journal.cadence, OraReconCadence.monthly);
      expect(
        (await OraReconStore(meta).load()).cadence,
        OraReconCadence.monthly,
      );
    });
  });
}
