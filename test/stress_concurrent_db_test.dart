// بند ٢٩ — اختبار ضغط قاعدة البيانات عند تزامن الاستيراد والقراءة والنسخ
// الاحتياطي.
//
// بيشغّل على قاعدة ملف حقيقية: ٤ مستوردين متوازيين، قارئين في لوب، نسخة
// احتياطية في لوب، واتصال تاني مفتوح على نفس الملف بيكتب (زي عملية تانية).
// بيتحقق إن مفيش صف ضاع، ولا مفتاح اتكرر، ولا قفل فضل قافل القاعدة بعد الضغط.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart';
import 'package:smart_bank_tracker_egypt/piastres.dart';
import 'package:smart_bank_tracker_egypt/sms_inbox.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_isolation.dart';

const String _sender = 'NBE';
const int _importers = 4;
const int _perImporter = 150;
const int _foreignWrites = 40;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  setUpAll(isolateTestDatabases);

  final db = DatabaseService.instance;

  setUp(() async {
    await db.clearAllForTesting();
  });

  test('parallel import + read + backup loses no row and leaves no lock', () async {
    final Database database = await db.database;
    final String dbPath = database.path;
    expect(File(dbPath).existsSync(), isTrue);

    for (int i = 0; i < 3; i++) {
      await db.addAccount(
        bankName: 'بنك ${i + 1}',
        accountType: 'bank_account',
        last4: '900$i',
        initialBalance: 10000,
      );
    }

    final Stopwatch clock = Stopwatch()..start();
    final List<String> failures = <String>[];
    int lockedErrors = 0;
    int saved = 0;
    int duplicates = 0;
    int rejected = 0;
    int reads = 0;
    int backups = 0;
    int foreignWritten = 0;

    Future<void> importer(int worker) async {
      for (int i = 0; i < _perImporter; i++) {
        final String body =
            'تم خصم مبلغ ${(worker + 1) * 100 + i}.00 جم من حسابك ***900'
            '${worker % 3}';
        try {
          final InboxImportOutcome outcome = await db.importSms(
            _sender,
            body,
            receivedAt: DateTime.utc(
              2026,
              12,
              10,
              8,
            ).add(Duration(minutes: worker * 1000 + i)),
          );
          switch (outcome) {
            case InboxImportOutcome.saved:
              saved++;
            case InboxImportOutcome.duplicate:
              duplicates++;
            case InboxImportOutcome.rejected:
              rejected++;
          }
        } catch (error) {
          final String text = '$error';
          if (text.toLowerCase().contains('locked') ||
              text.toLowerCase().contains('busy')) {
            lockedErrors++;
          }
          failures.add('importer $worker #$i: $error');
        }
      }
    }

    Future<void> reader(int id) async {
      final Stopwatch mine = Stopwatch()..start();
      while (mine.elapsedMilliseconds < 3000) {
        try {
          final List<Map<String, dynamic>> rows = await db.getTransactions();
          for (final Map<String, dynamic> row in rows) {
            final Object? amount = row['amount'];
            if (amount is! num) {
              failures.add('reader $id: صف بلا مبلغ');
            }
            if (row['title'] == null || (row['title'] as String).isEmpty) {
              failures.add('reader $id: صف بلا عنوان');
            }
          }
          reads++;
        } catch (error) {
          failures.add('reader $id: $error');
        }
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
    }

    Future<void> backer() async {
      final Stopwatch mine = Stopwatch()..start();
      while (mine.elapsedMilliseconds < 3000) {
        try {
          final String json = await db.exportBackupJson();
          final Map<String, dynamic> parsed =
              jsonDecode(json) as Map<String, dynamic>;
          if (parsed['app'] != 'SmartBankTrackerEgypt' ||
              parsed['accounts'] is! List ||
              parsed['transactions'] is! List) {
            failures.add('backup: ملف ناقص');
          }
          backups++;
        } catch (error) {
          failures.add('backup: $error');
        }
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    }

    await Future.wait<void>(<Future<void>>[
      for (int w = 0; w < _importers; w++) importer(w),
      reader(0),
      reader(1),
      backer(),
    ]);
    clock.stop();

    expect(failures, isEmpty, reason: 'الضغط طلّع أخطاء');
    expect(lockedErrors, 0, reason: 'قفل قاعدة البيانات اتكسر تحت الضغط');

    expect(
      saved + duplicates + rejected,
      _importers * _perImporter,
      reason: 'رسالة من الضغط ضاعت',
    );
    final List<Map<String, Object?>> count = await database.rawQuery(
      'SELECT COUNT(*) AS n FROM transactions',
    );
    expect(
      count.first['n'],
      saved,
      reason: 'عدد الصفوف في القاعدة مش زي اللي اتسجل',
    );
    final List<Map<String, Object?>> repeated = await database.rawQuery(
      'SELECT dedupe_key FROM transactions WHERE dedupe_key IS NOT NULL '
      'GROUP BY dedupe_key HAVING COUNT(*) > 1',
    );
    expect(repeated, isEmpty, reason: 'مفتاح تكرار اتكرر تحت الضغط');
    final List<Map<String, Object?>> orphans = await database.rawQuery(
      'SELECT COUNT(*) AS n FROM transactions t LEFT JOIN accounts a '
      'ON a.id = t.account_id WHERE t.account_id IS NOT NULL AND a.id IS NULL',
    );
    expect(orphans.first['n'], 0, reason: 'صف يتيم بعد الضغط');

    expect(reads, greaterThan(0), reason: 'القارئ ما قراش ولا مرة');
    expect(backups, greaterThan(0), reason: 'النسخة ما اشتغلتش ولا مرة');

    final Stopwatch after = Stopwatch()..start();
    final InboxImportOutcome last = await db.importSms(
      _sender,
      'تم خصم مبلغ 9.00 جم من حسابك ***9000',
      receivedAt: DateTime.utc(2026, 12, 12, 9),
    );
    after.stop();
    expect(
      last,
      InboxImportOutcome.saved,
      reason: 'كتابة بعد الضغط ما نجحتش (قفل دايم؟)',
    );
    expect(
      after.elapsedMilliseconds,
      lessThan(5000),
      reason: 'الكتابة بعد الضغط خدت وقت طويل',
    );

    // ignore: avoid_print
    print(
      'STRESS rows=${count.first['n']} saved=$saved dup=$duplicates '
      'rejected=$rejected reads=$reads backups=$backups '
      'locked=$lockedErrors '
      'ms=${clock.elapsedMilliseconds}',
    );
  }, timeout: const Timeout(Duration(minutes: 6)));

  // اتصال تاني على نفس الملف بيكتب في نفس الوقت. القياس هنا هو اللي بيحدد
  // إذا كان الحل محتاج تغيير في التخزين (WAL أو طابور كتابة) — والقرار لصاحب المشروع.
  test('a second writer on the same file during an import', () async {
    final Database database = await db.database;
    final String dbPath = database.path;
    await db.addAccount(
      bankName: 'بنك ١',
      accountType: 'bank_account',
      last4: '9000',
      initialBalance: 10000,
    );

    final List<String> outcomes = <String>[];
    Future<void> importer() async {
      for (int i = 0; i < 150; i++) {
        await db.importSms(
          _sender,
          'تم خصم مبلغ ${100 + i}.00 جم من حسابك ***9000',
          receivedAt: DateTime.utc(2026, 12, 10, 8).add(Duration(minutes: i)),
        );
      }
    }

    final Future<void> importing = importer();
    Database? second;
    try {
      second = await databaseFactory.openDatabase(
        dbPath,
        options: OpenDatabaseOptions(singleInstance: false),
      );
      await second.rawQuery('PRAGMA busy_timeout = 5000');
      final List<Map<String, Object?>> busy = await second.rawQuery(
        'PRAGMA busy_timeout',
      );
      // نفس سياسة الطابور اللي في DatabaseService.serializedWrite: إعادة
      // محاولة بفاصل قصير بدل ما «database is locked» توصل للمستخدم.
      const List<int> retryDelays = <int>[
        40,
        120,
        300,
        700,
        1500,
        1500,
        1500,
        1500,
      ];
      final Stopwatch clock = Stopwatch()..start();
      int attempts = 0;
      String outcome = '';
      for (int attempt = 0; attempt <= retryDelays.length; attempt++) {
        attempts++;
        try {
          await second.insert('app_meta', <String, Object?>{
            'key': 'second_writer',
            'value': '1',
          }, conflictAlgorithm: ConflictAlgorithm.replace);
          outcome = 'ok';
          break;
        } catch (error) {
          final String text = '$error'.toLowerCase();
          final bool busy = text.contains('locked') || text.contains('busy');
          if (!busy || attempt == retryDelays.length) {
            outcome = 'failed: ${'$error'.split('\n').first}';
            break;
          }
          await Future<void>.delayed(
            Duration(milliseconds: retryDelays[attempt]),
          );
        }
      }
      outcomes.add(
        'second writer $outcome after '
        '${clock.elapsedMilliseconds}ms in $attempts attempt(s) '
        '(busy_timeout=${busy.first.values.first})',
      );

      // وفي نفس اللحظة: القارئ على الاتصال التاني مابيتقفلش بفضل WAL.
      final List<Map<String, Object?>> readDuring = await second.rawQuery(
        'SELECT COUNT(*) AS n FROM transactions',
      );
      outcomes.add('reader during import saw ${readDuring.first['n']} rows');
    } finally {
      await second?.close();
      await importing;
    }

    // ignore: avoid_print
    print('SECOND WRITER ${outcomes.join(' | ')}');
    // ignore: avoid_print
    print('SECOND WRITER ${outcomes.join(' | ')}');
    expect(outcomes, isNotEmpty);
    expect(
      outcomes.first,
      startsWith('second writer ok'),
      reason: 'الكاتب التاني ما نجحش بعد WAL والطابور',
    );
    final List<Map<String, Object?>> mode = await database.rawQuery(
      'PRAGMA journal_mode',
    );
    expect(
      '${mode.first.values.first}'.toLowerCase(),
      'wal',
      reason: 'قاعدة التطبيق مش في وضع WAL',
    );
  });
}
