// الإدخال الأوفلاين ما بيضيعش: لا بمدة، ولا بإعادة تشغيل، ولا بمزامنة بتعيد.
//
// البند ٣٨ بقرار المستخدم: الكتابة المحلية دايمًا، وشيل المسح بعد ٧ أيام.
// الاختبار ده بيثبت الحالتين اللي كانوا بيضيعوا: إدخال عدّى ٧ أيام، وإدخال
// الكتابة بتاعته فشلت.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/tracks/ingest_a/ledger_writer.dart';
import 'package:smart_bank_tracker_egypt/tracks/ingest_a/offline_queue.dart';

class _CountingLedger implements OraLedger {
  final List<LedgerEntry> written = <LedgerEntry>[];
  bool throws = false;

  @override
  Future<LedgerResult> write(LedgerEntry entry) async {
    if (throws) throw StateError('القاعدة وقعت');
    written.add(entry);
    return LedgerResult(transactionId: written.length);
  }
}

LedgerEntry _entry(String key) => LedgerEntry(
  title: 'CARREFOUR',
  type: 'debit',
  amount: 250,
  categoryId: 'food',
  date: DateTime(2026, 12, 10, 18, 20),
  rawText: 'تم خصم 250.00 جم',
  sourceLabel: 'manual',
  dedupeKey: key,
);

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('ora_offline_kept_');
  });

  tearDown(() async {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  OfflineEntryQueue queueAt(DateTime Function() now) =>
      OfflineEntryQueue(directory: () async => dir, now: now);

  test(
    'عدّى ٧ أيام: لسه في الطابور، وبيتسجل بعد إعادة التشغيل، مرة واحدة بس',
    () async {
      final DateTime t0 = DateTime(2026, 12, 1, 9);
      DateTime now = t0;
      await queueAt(() => now).add(_entry('k1').toJson());

      // ٨ أيام من غير مزامنة — ده اللي كان بيتمسح قبل البند.
      now = t0.add(const Duration(days: 8));
      expect(
        await queueAt(() => now).pending(),
        hasLength(1),
        reason: 'مفيش مسح بالمدة: الإدخال اللي المستخدم كتبه مايتشالش',
      );

      final _CountingLedger ledger = _CountingLedger();
      final QueueSyncReport first = await syncQueuedEntries(
        queue: queueAt(() => now),
        ledger: ledger,
      );
      expect(first.saved, 1, reason: 'اتسجل بعد ٨ أيام');
      expect(ledger.written, hasLength(1), reason: 'كتابة واحدة');
      expect(
        await queueAt(() => now).pending(),
        isEmpty,
        reason: 'اتشال من الطابور لأنه اتسجل',
      );

      // إعادة تشغيل: طابور جديد على نفس المجلد، ونفس الدفتر.
      final QueueSyncReport second = await syncQueuedEntries(
        queue: queueAt(() => now),
        ledger: ledger,
      );
      expect(second.saved, 0);
      expect(second.duplicates, 0);
      expect(
        ledger.written,
        hasLength(1),
        reason: 'المزامنة التانية ما سجلتش نفس الحركة تاني',
      );

      // محاولة تالتة كمان، عشان «لو المزامنة أعادت المحاولة».
      final QueueSyncReport third = await syncQueuedEntries(
        queue: queueAt(() => now),
        ledger: ledger,
      );
      expect(third.saved, 0);
      expect(ledger.written, hasLength(1));
    },
  );

  test('الكتابة فشلت: الإدخال يفضل في الطابور ويتسجل مرة واحدة في المحاولة اللي بعدها', () async {
    await queueAt(() => DateTime(2026, 12, 1)).add(_entry('k2').toJson());

    final _CountingLedger ledger = _CountingLedger()..throws = true;
    final QueueSyncReport failed = await syncQueuedEntries(
      queue: queueAt(() => DateTime(2026, 12, 1)),
      ledger: ledger,
    );
    expect(failed.saved, 0);
    expect(failed.failed, 1);
    expect(
      await queueAt(() => DateTime(2026, 12, 1)).pending(),
      hasLength(1),
      reason: 'ما اتمسحش من الطابور لما الكتابة فشلت',
    );

    ledger.throws = false;
    // إعادة تشغيل بعد ٢٠ يوم من الإدخال، والمزامنة بتنجح.
    final QueueSyncReport retried = await syncQueuedEntries(
      queue: queueAt(() => DateTime(2026, 12, 20)),
      ledger: ledger,
    );
    expect(retried.saved, 1);
    expect(ledger.written, hasLength(1), reason: 'مرة واحدة، مش مرتين');
    expect(await queueAt(() => DateTime(2026, 12, 20)).pending(), isEmpty);
  });
}
