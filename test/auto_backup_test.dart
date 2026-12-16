// النسخة الاحتياطية التلقائية: الموعد الأسبوعي، والملفات، والاحتفاظ بآخر ٨.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/auto_backup.dart';

class _FakeMeta implements BackupMetaStore {
  final Map<String, String> values = <String, String>{};
  @override
  Future<String?> readMeta(String key) async => values[key];
  @override
  Future<void> writeMeta(String key, String value) async {
    values[key] = value;
  }
}

void main() {
  // ٥ ديسمبر ٢٠٢٦ سبت.
  final DateTime saturdayMorning = DateTime(2026, 12, 5, 2);

  test('الموعد الأسبوعي: اللي فات واللي جاي', () {
    expect(previousSlot(DateTime(2026, 12, 5, 4), DateTime.saturday, 3),
        DateTime(2026, 12, 5, 3));
    expect(previousSlot(saturdayMorning, DateTime.saturday, 3),
        DateTime(2026, 11, 28, 3));
    expect(nextSlot(saturdayMorning, DateTime.saturday, 3),
        DateTime(2026, 12, 5, 3));
    expect(nextSlot(DateTime(2026, 12, 5, 4), DateTime.saturday, 3),
        DateTime(2026, 12, 12, 3));
  });

  test('متى تتنفذ: بعد أول موعد، وبعد آخر نسخة', () {
    const AutoBackupSettings off = AutoBackupSettings(enabled: false);
    expect(
        isAutoBackupDue(now: DateTime(2026, 12, 5, 4), settings: off), isFalse,
        reason: 'متوقفة');

    // اتفعّلت ٣٠ نوفمبر ومفيش نسخة لسه: أول موعد بعدها هو ٥ ديسمبر ٣.
    final AutoBackupSettings fresh = AutoBackupSettings(
      enabled: true,
      weekday: DateTime.saturday,
      hour: 3,
      since: DateTime(2026, 11, 30, 10),
    );
    expect(isAutoBackupDue(now: saturdayMorning, settings: fresh), isFalse,
        reason: 'لسه قبل الموعد');
    expect(isAutoBackupDue(now: DateTime(2026, 12, 5, 4), settings: fresh),
        isTrue,
        reason: 'عدّى الموعد ومفيش نسخة');

    // عملت نسخة ٥ ديسمبر ٣:٠٥ — مفيش تاني قبل الأسبوع اللي بعده.
    final AutoBackupSettings ran = fresh.copyWith(lastAt: DateTime(2026, 12, 5, 3, 5));
    expect(isAutoBackupDue(now: DateTime(2026, 12, 6, 12), settings: ran), isFalse);
    expect(isAutoBackupDue(now: DateTime(2026, 12, 12, 3, 30), settings: ran),
        isTrue);
  });

  test('المخزن بيرجّع ويكتب نفس الإعدادات', () async {
    final _FakeMeta meta = _FakeMeta();
    final AutoBackupStore store = AutoBackupStore(meta);
    expect((await store.read()).enabled, isFalse);

    final AutoBackupSettings settings = AutoBackupSettings(
      enabled: true,
      weekday: DateTime.monday,
      hour: 21,
      since: DateTime(2026, 12, 1, 9),
    );
    await store.write(settings);
    final AutoBackupSettings back = await store.read();
    expect(back.enabled, isTrue);
    expect(back.weekday, DateTime.monday);
    expect(back.hour, 21);
    expect(back.since!.toUtc(), settings.since!.toUtc());

    await store.markRan(at: DateTime(2026, 12, 7, 21, 2), path: '/x/a.json');
    final AutoBackupSettings afterRun = await store.read();
    expect(afterRun.lastAt!.toUtc(), DateTime(2026, 12, 7, 21, 2).toUtc());
    expect(afterRun.lastPath, '/x/a.json');
  });

  test('الملف بيتكتب باسم تاريخه، والاحتفاظ بآخر ٨', () async {
    final Directory dir = await Directory.systemTemp.createTemp('auto-backup');
    addTearDown(() => dir.delete(recursive: true));

    final File first =
        await writeAutoBackup('{"a":1}', dir: dir, at: DateTime(2026, 12, 5, 3));
    expect(first.path.endsWith('smart-wallet-auto-2026-12-05.json'), isTrue);
    expect(first.readAsStringSync(), '{"a":1}');

    // ١٠ نسخ: الأقدم بيتمسح.
    for (var i = 1; i <= 9; i++) {
      await writeAutoBackup('{}', dir: dir, at: DateTime(2026, 12, 5 + i, 3));
    }
    final List<File> kept = await pruneAutoBackups(dir);
    expect(kept, hasLength(8));
    final List<String> names =
        dir.listSync().whereType<File>().map((File f) => f.uri.pathSegments.last).toList()
          ..sort();
    expect(names, hasLength(8));
    // ١٠ نسخ (٥ ديسمبر + ٦..١٤)، والاحتفاظ ٨: أول اتنين اتمسحوا.
    expect(names.first, 'smart-wallet-auto-2026-12-07.json',
        reason: 'نسخ ٥ و٦ ديسمبر اتشالت');
    expect(names.last, 'smart-wallet-auto-2026-12-14.json');
  });

  test('اللي بيتعرض في الصف: اليوم والساعة', () {
    expect(weekdayLabel(DateTime.saturday), 'السبت');
    expect(hourLabel(3), '3 ص');
    expect(hourLabel(15), '3 م');
    expect(backupWhenLabel(DateTime(2026, 12, 5, 3)), 'السبت 5 ديسمبر، 3 ص');
  });
}
