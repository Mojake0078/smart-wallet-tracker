// هل صف النسخة التلقائية بيعرض حاجة بتتغيّر بالتاريخ؟
//
// الاختبار ده بيثبت إن صف النسخة التلقائية في حالته المتوقفة (مفيش إعدادات
// محفوظة) مابيعرضش تاريخ، وإن الحالة الشغّالة بتعرض «الجاية: …» اللي بتتحسب
// من النهاردة.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/auto_backup.dart';

class _Meta extends BackupMetaStore {
  _Meta([Map<String, String>? seed]) : _values = <String, String>{...?seed};

  final Map<String, String> _values;

  @override
  Future<String?> readMeta(String key) async => _values[key];

  @override
  Future<void> writeMeta(String key, String value) async =>
      _values[key] = value;
}

Future<String> _subtitle(
  WidgetTester tester,
  DateTime now, {
  Map<String, String>? seed,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: AutoBackupTile(
          store: AutoBackupStore(_Meta(seed)),
          onRunNow: () async => null,
          available: true,
          now: now,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  final SwitchListTile tile = tester.widget<SwitchListTile>(
    find.byKey(const Key('settings-auto-backup')),
  );
  return (tile.subtitle! as Text).data!;
}

void main() {
  testWidgets('الصف المتوقف مابيعرضش أي تاريخ، في أي يوم', (
    WidgetTester tester,
  ) async {
    final String december = await _subtitle(tester, DateTime(2026, 12, 16, 12));
    final String january = await _subtitle(tester, DateTime(2027, 1, 5, 12));

    expect(
      december,
      january,
      reason: 'الحالة المتوقفة لازم تكون نص ثابت مهما كان اليوم',
    );
    expect(
      december,
      isNot(matches(RegExp(r'\d'))),
      reason: 'مفيش رقم تاريخ في الحالة المتوقفة',
    );
    expect(december, contains('متوقفة'));
  });

  testWidgets(
    'الحالة الشغّالة بتعرض «الجاية» محسوبة من اليوم، فبتتغيّر بالتاريخ',
    (WidgetTester tester) async {
      final Map<String, String> seed = <String, String>{
        AutoBackupStore.enabledKey: '1',
        AutoBackupStore.weekdayKey: '${DateTime.saturday}',
        AutoBackupStore.hourKey: '3',
      };
      final String december = await _subtitle(
        tester,
        DateTime(2026, 12, 16, 12),
        seed: seed,
      );
      final String january = await _subtitle(
        tester,
        DateTime(2027, 1, 5, 12),
        seed: seed,
      );

      expect(december, contains('الجاية:'));
      expect(january, contains('الجاية:'));
      expect(
        december,
        isNot(january),
        reason:
            'الموعد الجاي بيتحسب من النهاردة، فالسطر ده بيتغيّر مع التاريخ؛ '
            'أي لقطة بتصوّره لازم تثبّت now',
      );
    },
  );
}
