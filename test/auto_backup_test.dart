// النسخة الاحتياطية التلقائية: الموعد الأسبوعي، والملفات، والاحتفاظ بآخر ٨.
import 'package:flutter/material.dart';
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
    expect(
      previousSlot(DateTime(2026, 12, 5, 4), DateTime.saturday, 3),
      DateTime(2026, 12, 5, 3),
    );
    expect(
      previousSlot(saturdayMorning, DateTime.saturday, 3),
      DateTime(2026, 11, 28, 3),
    );
    expect(
      nextSlot(saturdayMorning, DateTime.saturday, 3),
      DateTime(2026, 12, 5, 3),
    );
    expect(
      nextSlot(DateTime(2026, 12, 5, 4), DateTime.saturday, 3),
      DateTime(2026, 12, 12, 3),
    );
  });

  test('متى تتنفذ: بعد أول موعد، وبعد آخر نسخة', () {
    const AutoBackupSettings off = AutoBackupSettings(enabled: false);
    expect(
      isAutoBackupDue(now: DateTime(2026, 12, 5, 4), settings: off),
      isFalse,
      reason: 'متوقفة',
    );

    // اتفعّلت ٣٠ نوفمبر ومفيش نسخة لسه: أول موعد بعدها هو ٥ ديسمبر ٣.
    final AutoBackupSettings fresh = AutoBackupSettings(
      enabled: true,
      weekday: DateTime.saturday,
      hour: 3,
      since: DateTime(2026, 11, 30, 10),
    );
    expect(
      isAutoBackupDue(now: saturdayMorning, settings: fresh),
      isFalse,
      reason: 'لسه قبل الموعد',
    );
    expect(
      isAutoBackupDue(now: DateTime(2026, 12, 5, 4), settings: fresh),
      isTrue,
      reason: 'عدّى الموعد ومفيش نسخة',
    );

    // عملت نسخة ٥ ديسمبر ٣:٠٥ — مفيش تاني قبل الأسبوع اللي بعده.
    final AutoBackupSettings ran = fresh.copyWith(
      lastAt: DateTime(2026, 12, 5, 3, 5),
    );
    expect(
      isAutoBackupDue(now: DateTime(2026, 12, 6, 12), settings: ran),
      isFalse,
    );
    expect(
      isAutoBackupDue(now: DateTime(2026, 12, 12, 3, 30), settings: ran),
      isTrue,
    );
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

  test('اللي بيتعرض في الصف: اليوم والساعة', () {
    expect(weekdayLabel(DateTime.saturday), 'السبت');
    expect(hourLabel(3), '3 ص');
    expect(hourLabel(15), '3 م');
    expect(backupWhenLabel(DateTime(2026, 12, 5, 3)), 'السبت 5 ديسمبر، 3 ص');
  });

  test('النسخة التلقائية متاحة من أندرويد ١٠ (API 29) وطالع', () {
    expect(automaticBackupAvailable(osVersion: 'Android 9 (API 28)'), isFalse);
    expect(automaticBackupAvailable(osVersion: 'Android 10 (API 29)'), isTrue);
    expect(automaticBackupAvailable(osVersion: 'Android 14 (API 34)'), isTrue);
    // مش أندرويد أو صيغة مش معروفة: زي الأول، متاحة.
    expect(automaticBackupAvailable(osVersion: 'Linux 6.1'), isTrue);
  });

  testWidgets('تحت أندرويد ١٠: الصف بيقول إنها مش متاحة، ومفيش سويتش', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AutoBackupTile(
            store: AutoBackupStore(_FakeMeta()),
            onRunNow: () async => null,
            available: false,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('النسخة التلقائية متاحة من أندرويد ١٠ وأحدث.'),
      findsOneWidget,
    );
    expect(find.byType(SwitchListTile), findsNothing);
    expect(find.byKey(const Key('auto-backup-run-now')), findsNothing);
    expect(find.byKey(const Key('auto-backup-pick-time')), findsNothing);
  });
}
