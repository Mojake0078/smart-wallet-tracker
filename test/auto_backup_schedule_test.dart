// الجدولة في الخلفية: بتتسجّل مع التفعيل، بتتلغي مع القفل، وبترجع موجودة بعد
// إعادة تشغيل التطبيق من الإعدادات المحفوظة.
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/auto_backup.dart';
import 'package:smart_bank_tracker_egypt/auto_backup_scheduler.dart';

class _FakeMeta implements BackupMetaStore {
  final Map<String, String> values = <String, String>{};
  @override
  Future<String?> readMeta(String key) async => values[key];
  @override
  Future<void> writeMeta(String key, String value) async {
    values[key] = value;
  }
}

class _FakeScheduler implements AutoBackupScheduler {
  final List<String> calls = <String>[];
  int? weekday;
  int? hour;

  @override
  Future<void> ensureWeekly({required int weekday, required int hour}) async {
    this.weekday = weekday;
    this.hour = hour;
    calls.add('ensure($weekday,$hour)');
  }

  @override
  Future<void> cancel() async => calls.add('cancel');
}

void main() {
  test('مفعّلة: بتتسجّل بنفس اليوم والساعة المحفوظين', () async {
    final _FakeMeta meta = _FakeMeta();
    final AutoBackupStore store = AutoBackupStore(meta);
    await store.write(
      const AutoBackupSettings(
        enabled: true,
        weekday: DateTime.saturday,
        hour: 3,
      ),
    );
    final _FakeScheduler scheduler = _FakeScheduler();
    await applyAutoBackupSchedule(store: store, scheduler: scheduler);
    expect(scheduler.calls, <String>['ensure(6,3)']);
  });

  test('مقفولة: الشغل بيتلغي', () async {
    final _FakeMeta meta = _FakeMeta();
    final AutoBackupStore store = AutoBackupStore(meta);
    await store.write(const AutoBackupSettings(enabled: false));
    final _FakeScheduler scheduler = _FakeScheduler();
    await applyAutoBackupSchedule(store: store, scheduler: scheduler);
    expect(scheduler.calls, <String>['cancel']);
  });

  // إعادة تشغيل التطبيق: مخزن جديد فوق نفس القاعدة، والمجدول بيتسجّل تاني من
  // الإعدادات — فالشغل بيرجع موجود من غير ما المستخدم يفتح الإعدادات.
  test('الجدولة بتفضل بعد إعادة التشغيل', () async {
    final _FakeMeta meta = _FakeMeta();
    await AutoBackupStore(meta).write(
      const AutoBackupSettings(
        enabled: true,
        weekday: DateTime.monday,
        hour: 21,
      ),
    );

    final _FakeScheduler firstLaunch = _FakeScheduler();
    await applyAutoBackupSchedule(
      store: AutoBackupStore(meta),
      scheduler: firstLaunch,
    );
    final _FakeScheduler secondLaunch = _FakeScheduler();
    await applyAutoBackupSchedule(
      store: AutoBackupStore(meta),
      scheduler: secondLaunch,
    );

    expect(firstLaunch.calls, <String>['ensure(1,21)']);
    expect(secondLaunch.calls, <String>[
      'ensure(1,21)',
    ], reason: 'نفس التسجيل بيترجع بعد إعادة التشغيل');
  });

  test('التأخير لحد أول موعد', () {
    // ٥ ديسمبر ٢٠٢٦ سبت، الساعة ٢:٠٠ قبل موعد ٣:٠٠ بساعة.
    final Duration delay = delayUntilNextSlot(
      DateTime(2026, 12, 5, 2),
      DateTime.saturday,
      3,
    );
    expect(delay, const Duration(hours: 1));
  });
}
