// بند ٦٠: الأداء والذاكرة مع آلاف الحركات.
//
// الاختبارات الموجودة بتقيس الاستيراد (500 و1000 رسالة) والتزامن، لكن مفيش
// قياس للي بيحصل لما الجدول نفسه يكبر: الشاشة الرئيسية بتقرا كل الحركات
// بـgetTransactions() في الذاكرة، فالسؤال هو زمن التحميل وحجم الذاكرة عند
// ٥٠٠٠ صف. الاختبار ده بيقيس الاتنين وبيحط سقوف واسعة عشان ما يبقاش اختبار
// عائم، وبيطبع تقرير عشان الرقم يبان في اللوج.
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:smart_bank_tracker_egypt/money_storage.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_isolation.dart';

const int _rows = 5000;

int _rssMb() => ProcessInfo.currentRss ~/ (1024 * 1024);

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  setUpAll(() async {
    await isolateTestDatabases();
  });

  test('خمسة آلاف حركة: الاستيراد والتحميل والذاكرة', () async {
    final app.DatabaseService service = await app.DatabaseService.openForTesting();
    final Database db = await service.database;

    final int rssBefore = _rssMb();

    final Stopwatch seedWatch = Stopwatch()..start();
    await db.transaction((Transaction txn) async {
      for (int i = 0; i < _rows; i++) {
        await txn.insertPounds('transactions', <String, Object?>{
          'title': 'حركة $i',
          'type': i.isEven ? 'debit' : 'credit',
          'amount': 10.0 + (i % 400),
          'category': i.isEven ? 'طعام' : 'دخل',
          'raw_sms': 'benchmark $i',
          'source_sender': 'BENCH',
          'received_at':
              DateTime(2026, 1 + (i % 12), 1 + (i % 27), 9, 30).toIso8601String(),
          'created_at': DateTime(2026, 12, 26, 12).toIso8601String(),
          'dedupe_key': 'benchmark-$i',
        });
      }
    });
    seedWatch.stop();

    final int rssAfterSeed = _rssMb();

    final Stopwatch loadWatch = Stopwatch()..start();
    final List<Map<String, dynamic>> loaded = await service.getTransactions();
    loadWatch.stop();

    final int rssAfterLoad = _rssMb();

    // تحميل تاني وتالت: لو فيه تسريب لكل تحميل، الرقم بيزيد كل مرة.
    for (int i = 0; i < 2; i++) {
      await service.getTransactions();
    }
    final int rssAfterRepeat = _rssMb();

    final String report = 'BENCH_THOUSANDS rows=${loaded.length} '
        'seed_ms=${seedWatch.elapsedMilliseconds} '
        'load_ms=${loadWatch.elapsedMilliseconds} '
        'rss_mb=$rssBefore/$rssAfterSeed/$rssAfterLoad/$rssAfterRepeat';
    debugPrint(report);

    expect(loaded.length, _rows, reason: 'كل الصفوف لازم ترجع');
    expect(seedWatch.elapsed, lessThan(const Duration(seconds: 120)),
        reason: 'إدخال $_rows صف لازم يخلص في دقيقتين');
    expect(loadWatch.elapsed, lessThan(const Duration(seconds: 10)),
        reason: 'تحميل $_rows صف في الذاكرة لازم يخلص في ١٠ ثواني');
    expect(rssAfterLoad - rssBefore, lessThan(600),
        reason: 'الذاكرة بعد التحميل مش المفروض تزيد أكتر من ٦٠٠ ميجا');
    expect(rssAfterRepeat - rssAfterLoad, lessThan(200),
        reason: 'التحميل المتكرر مش المفروض يسرّب ذاكرة');
  }, timeout: const Timeout(Duration(minutes: 6)));
}
