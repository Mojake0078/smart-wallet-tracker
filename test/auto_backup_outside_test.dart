// النسخة بتتحفظ **بره** مساحة التطبيق: مكان يبان للمستخدم وبيفضل بعد إلغاء
// التثبيت. الاختبار بيتحقق من الملف اللي بيوصل للتخزين الخارجي ومن التسجيل.
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/auto_backup.dart';
import 'package:smart_bank_tracker_egypt/backup_storage.dart';

class _FakeMeta implements BackupMetaStore {
  final Map<String, String> values = <String, String>{};
  @override
  Future<String?> readMeta(String key) async => values[key];
  @override
  Future<void> writeMeta(String key, String value) async {
    values[key] = value;
  }
}

class _FakeStorage implements BackupStorage {
  _FakeStorage({this.path = 'Download/SmartWallet/smart-wallet-auto-2026-12-05.json'});

  final String? path;
  String? fileName;
  Uint8List? bytes;

  @override
  Future<String?> save({required String fileName, required Uint8List bytes}) async {
    this.fileName = fileName;
    this.bytes = bytes;
    return path;
  }
}

void main() {
  test('الملف بيروح لمكان بره التطبيق بالاسم والبايتات الصح', () async {
    final _FakeMeta meta = _FakeMeta();
    final AutoBackupStore store = AutoBackupStore(meta);
    final _FakeStorage storage = _FakeStorage();
    const String json = '{"app":"SmartBankTrackerEgypt","accounts":[]}';

    final String? path = await AutoBackupRunner(
      store: store,
      storage: storage,
      exportJson: () async => json,
      now: () => DateTime(2026, 12, 5, 3, 4),
    ).run();

    expect(storage.fileName, 'smart-wallet-auto-2026-12-05.json');
    expect(utf8.decode(storage.bytes!), json);
    expect(path, storage.path);
    expect(path, startsWith('Download/SmartWallet/'));

    // والتسجيل اتحفظ: المسار الخارجي نفسه، مش مسار جوه التطبيق.
    final AutoBackupSettings after = await store.read();
    expect(after.lastPath, storage.path);
    expect(after.lastAt!.toUtc(), DateTime(2026, 12, 5, 3, 4).toUtc());
  });

  test('لو الكتابة بره فشلت مفيش تسجيل لكذبة', () async {
    final _FakeMeta meta = _FakeMeta();
    final AutoBackupStore store = AutoBackupStore(meta);
    final _FakeStorage storage = _FakeStorage(path: null);

    final String? path = await AutoBackupRunner(
      store: store,
      storage: storage,
      exportJson: () async => '{}',
      now: () => DateTime(2026, 12, 5, 3),
    ).run();

    expect(path, isNull);
    final AutoBackupSettings after = await store.read();
    expect(after.lastAt, isNull, reason: 'مفيش نسخة اتعملت');
    expect(after.lastPath, isNull);
  });

  test('مسار العرض بيبان للمستخدم', () {
    expect(backupDisplayPath('smart-wallet-auto-2026-12-05.json'),
        'Download/SmartWallet/smart-wallet-auto-2026-12-05.json');
  });
}
