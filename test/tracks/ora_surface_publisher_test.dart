// نشر أرقام الشهر في ملف الودجت.
//
// اللي بيتحاسب هنا: الأرقام بتتحسب بقواعد spending.dart نفسها، والملف بيتكتب
// في مكان الودجت بيقرا منه، وفشل القراءة ما بيمسحش آخر أرقام صحيحة.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:smart_bank_tracker_egypt/tracks/surface/surface_publisher.dart';
import 'package:smart_bank_tracker_egypt/tracks/surface/surface_snapshot.dart';
import 'package:smart_bank_tracker_egypt/tracks/surface/surface_store.dart';

class _FakeSource implements SurfaceDataSource {
  _FakeSource({
    this.rows = const <Map<String, dynamic>>[],
    this.accounts = const <SurfaceAccount>[],
    this.fails = false,
  });

  final List<Map<String, dynamic>> rows;
  final List<SurfaceAccount> accounts;
  final bool fails;

  @override
  Future<List<SurfaceAccount>> openAccounts() async {
    if (fails) throw StateError('القاعدة مش متاحة');
    return accounts;
  }

  @override
  Future<List<Map<String, dynamic>>> transactionsInMonth(DateTime month) async {
    if (fails) throw StateError('القاعدة مش متاحة');
    return rows;
  }
}

Map<String, dynamic> _row(String type, double amount, String at) =>
    <String, dynamic>{
      'type': type,
      'amount': amount,
      'title': 'قهوة',
      'category': 'مطاعم',
      'raw_sms': '',
      'received_at': at,
    };

void main() {
  late Directory dir;
  late SurfaceFiles files;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('ora_surface_');
    files = SurfaceFiles(dir);
  });

  tearDown(() async {
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  test('المصروف والدخل بيتحسبوا بقواعد التطبيق وبيتكتبوا للودجت', () async {
    final SurfacePublisher publisher = SurfacePublisher(
      source: _FakeSource(
        rows: <Map<String, dynamic>>[
          _row('debit', 120.5, '2026-12-10T10:00:00'),
          _row('credit', 500, '2026-12-11T09:00:00'),
          // حركة الشهر اللي فات: مش من حقها تظهر في ملخص ديسمبر.
          _row('debit', 900, '2026-11-30T20:00:00'),
        ],
        accounts: const <SurfaceAccount>[
          SurfaceAccount(id: 7, label: 'بنك مصر · حساب بنكي · 4412'),
        ],
      ),
      files: files,
      clock: () => DateTime(2026, 12, 17, 15, 40),
    );

    final SurfaceSnapshot? published = await publisher.publish();
    expect(published, isNotNull);
    expect(published!.expenseText, '120.50 ج.م');
    expect(published.incomeText, '500.00 ج.م');
    expect(published.netText, '379.50 ج.م');

    final SurfaceSnapshot? onDisk = await files.readSnapshot();
    expect(onDisk, isNotNull);
    expect(onDisk!.monthLabel, 'ديسمبر 2026');
    expect(onDisk.expenseText, '120.50 ج.م');
    expect(onDisk.accounts.single.label, 'بنك مصر · حساب بنكي · 4412');
    expect(await files.snapshotFile.exists(), isTrue);
    expect(p.basename(files.snapshotFile.path), 'snapshot.json');
  });

  test('شهر مفيهوش ولا حركة بيطلع سبب مكتوب', () async {
    final SurfacePublisher publisher = SurfacePublisher(
      source: _FakeSource(),
      files: files,
      clock: () => DateTime(2026, 12, 17, 8, 0),
    );
    final SurfaceSnapshot? published = await publisher.publish();
    expect(published, isNotNull);
    expect(published!.hasNumbers, isFalse);
    expect(published.reason, contains('ديسمبر 2026'));
  });

  test('فشل القراءة مابيمسحش آخر أرقام صحيحة', () async {
    final SurfacePublisher good = SurfacePublisher(
      source: _FakeSource(
        rows: <Map<String, dynamic>>[_row('debit', 40, '2026-12-02T12:00:00')],
      ),
      files: files,
      clock: () => DateTime(2026, 12, 17, 10, 0),
    );
    expect(await good.publish(), isNotNull);

    final SurfacePublisher bad = SurfacePublisher(
      source: _FakeSource(fails: true),
      files: files,
      clock: () => DateTime(2026, 12, 17, 11, 0),
    );
    expect(await bad.publish(), isNull);

    final SurfaceSnapshot? onDisk = await files.readSnapshot();
    expect(onDisk, isNotNull);
    expect(onDisk!.expenseText, '40.00 ج.م');
    expect(onDisk.updatedText, 'آخر تحديث 10:00 ص');
  });
}
