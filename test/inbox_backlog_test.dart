// الرسايل القديمة: الفتح العادي بياخد الجديد بس، والأرشيف ورا زر.
//
// الاختبارات دي بتشغّل نفس المنطق اللي التطبيق بيشغّله (inbox_backlog.dart)
// على قاعدة بيانات حقيقية ومصدر رسائل مزيّف، فالحكم على الأرقام مش على شكل
// الشاشة: كام رسالة اتقرأت، كام اتسجل، وكام اترفضت.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/inbox_backlog.dart';
import 'package:smart_bank_tracker_egypt/main.dart';
import 'package:smart_bank_tracker_egypt/sms_inbox.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_isolation.dart';

/// صندوق رسائل ثابت بدل صندوق النظام، عشان الاختبار يشتغل من غير جهاز.
class _FakeInbox implements InboxMessageSource {
  _FakeInbox(this.messages);

  final List<InboxMessage> messages;
  int calls = 0;
  int lastLimit = 0;

  @override
  Future<List<InboxMessage>> recent({required int limit}) async {
    calls++;
    lastLimit = limit;
    return messages.take(limit).toList();
  }
}

String _debit(String amount, String merchant) =>
    'تم خصم مبلغ $amount جم من بطاقتك ***1234 لدى $merchant. '
    'رصيدك الحالي 900.00 جم';

const String _otp =
    'رمز التحقق الخاص بك هو 849201 لإتمام عملية بمبلغ 5,000.00 جم. '
    'لا تشارك الرمز مع أحد.';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  setUpAll(isolateTestDatabases);

  final DatabaseService db = DatabaseService.instance;

  setUp(() async {
    await db.clearAllForTesting();
  });

  test(
    'a relaunch imports only the messages that arrived since the last import',
    () async {
      final DateTime lastLaunch = DateTime(2026, 12, 12, 6, 0);
      await db.setLastInboxImportAt(lastLaunch);
      final _FakeInbox inbox = _FakeInbox(<InboxMessage>[
        // أرشيف: قبل آخر استيراد.
        InboxMessage(
          sender: 'NBE',
          body: _debit('120.00', 'CARREFOUR'),
          receivedAt: lastLaunch.subtract(const Duration(hours: 3)),
        ),
        InboxMessage(
          sender: 'NBE',
          body: _debit('240.00', 'TALABAT'),
          receivedAt: lastLaunch.subtract(const Duration(minutes: 5)),
        ),
        // جديدة: وصلت والتطبيق مقفول بعد آخر استيراد.
        InboxMessage(
          sender: 'NBE',
          body: _debit('360.00', 'AMAZON'),
          receivedAt: lastLaunch.add(const Duration(minutes: 30)),
        ),
      ]);

      final InboxImportSummary summary = await InboxBacklogImporter(
        store: db,
        source: inbox,
      ).importNewSinceLastRun(now: DateTime(2026, 12, 12, 7, 0));

      expect(summary.firstRun, isFalse);
      expect(summary.scanned, 3);
      expect(summary.saved, 1, reason: 'الجديدة بس هي اللي بتتسجل');
      expect(summary.skippedOld, 2, reason: 'الاتنين القدام بيفضلوا أرشيف');
      expect(
        await db.getTransactions(),
        hasLength(1),
        reason: 'الفتح العادي مايرجّعش الرسايل القديمة',
      );
      expect(
        await db.lastInboxImportAt(),
        DateTime(2026, 12, 12, 7, 0),
        reason: 'العلامة بتتقدّم لوقت الفحص',
      );
    },
  );

  test(
    'clearing the app data leaves the app empty, and only what arrives after '
    'the wipe comes in',
    () async {
      // المسح اللي في الإعدادات بيمسح الحسابات والمعاملات وبيحرّك علامة آخر
      // استيراد لوقت المسح (مش بيمسحها)، عشان الصندوق القديم مايرجعش.
      await db.clearAllForTesting();
      final DateTime wipe = DateTime.now();
      final _FakeInbox inbox = _FakeInbox(<InboxMessage>[
        InboxMessage(
          sender: 'NBE',
          body: _debit('120.00', 'CARREFOUR'),
          receivedAt: wipe.subtract(const Duration(days: 1)),
        ),
        InboxMessage(
          sender: 'CIB',
          body: _debit('240.00', 'TALABAT'),
          receivedAt: wipe.subtract(const Duration(minutes: 30)),
        ),
        InboxMessage(
          sender: 'BM',
          body: _debit('360.00', 'AMAZON'),
          receivedAt: wipe.subtract(const Duration(minutes: 1)),
        ),
      ]);
      final InboxBacklogImporter importer = InboxBacklogImporter(
        store: db,
        source: inbox,
      );

      final InboxImportSummary first = await importer.importNewSinceLastRun(
        now: wipe.add(const Duration(minutes: 1)),
      );
      expect(
        first.firstRun,
        isFalse,
        reason: 'المسح مش تثبيت جديد: العلامة بتتحرك لوقت المسح',
      );
      expect(first.saved, 0);
      expect(
        await db.getTransactions(),
        isEmpty,
        reason: 'التطبيق فاضي بعد المسح',
      );

      // إعادة فتح تانية بالصندوق القديم زي ما هو: لسه فاضي.
      final InboxImportSummary second = await importer.importNewSinceLastRun(
        now: wipe.add(const Duration(minutes: 2)),
      );
      expect(second.saved, 0);
      expect(
        await db.getTransactions(),
        isEmpty,
        reason: 'القديم مايرجعش لوحده مع إعادة الفتح',
      );

      // لكن رسالة توصل بعد المسح بتتسجل عادي.
      inbox.messages.add(
        InboxMessage(
          sender: 'NBE',
          body: _debit('500.00', 'UBER'),
          receivedAt: wipe.add(const Duration(minutes: 3)),
        ),
      );
      final InboxImportSummary third = await importer.importNewSinceLastRun(
        now: wipe.add(const Duration(minutes: 4)),
      );
      expect(third.saved, 1, reason: 'الجديد بعد المسح بيتسجل');
      expect(await db.getTransactions(), hasLength(1));
    },
  );

  test(
    'a fresh install imports a message that arrived after install and leaves '
    'the older inbox out',
    () async {
      // أول فتح على تثبيت جديد: مفيش علامة. الأرضية وقت التثبيت نفسه.
      final DateTime installedAt = DateTime(2026, 12, 12, 8, 0);
      await (await db.database).delete('app_meta');
      final _FakeInbox inbox = _FakeInbox(<InboxMessage>[
        // قبل التثبيت: أرشيف.
        InboxMessage(
          sender: 'NBE',
          body: _debit('120.00', 'CARREFOUR'),
          receivedAt: installedAt.subtract(const Duration(days: 2)),
        ),
        // بعد التثبيت وقبل أول فتح: جديدة، ومكانش لازم تضيع.
        InboxMessage(
          sender: 'NBE',
          body: _debit('240.00', 'TALABAT'),
          receivedAt: installedAt.add(const Duration(minutes: 5)),
        ),
      ]);
      final InboxImportSummary summary =
          await InboxBacklogImporter(
            store: db,
            source: inbox,
            firstInstallTime: () async => installedAt,
          ).importNewSinceLastRun(
            now: installedAt.add(const Duration(minutes: 30)),
          );

      expect(summary.firstRun, isTrue);
      expect(
        summary.saved,
        1,
        reason: 'الرسالة اللي بين التثبيت وأول فتح بتتسجل',
      );
      expect(summary.skippedOld, 1, reason: 'اللي قبل التثبيت أرشيف');
      expect(await db.getTransactions(), hasLength(1));
      expect(
        await db.lastInboxImportAt(),
        installedAt.add(const Duration(minutes: 30)),
        reason: 'بعد الفحص العلامة بتتحرك لدلوقتي',
      );
    },
  );

  test('when the install time is unavailable the first launch imports nothing '
      'and the inbox stays archive', () async {
    await (await db.database).delete('app_meta');
    final _FakeInbox inbox = _FakeInbox(<InboxMessage>[
      InboxMessage(
        sender: 'NBE',
        body: _debit('120.00', 'CARREFOUR'),
        receivedAt: DateTime.now().subtract(const Duration(days: 3)),
      ),
    ]);
    final InboxImportSummary summary = await InboxBacklogImporter(
      store: db,
      source: inbox,
      firstInstallTime: () async => null,
    ).importNewSinceLastRun();

    expect(summary.firstRun, isTrue);
    expect(summary.saved, 0, reason: 'من غير وقت تثبيت مفيش تخمين');
    expect(await db.getTransactions(), isEmpty);
  });

  test(
    'a message imported before a wipe does not come back after it',
    () async {
      // ده تسلسل المحاكي بالظبط: تثبيت، رسالة بتوصل، أول فتح بيستوردها، بعدين
      // واحد بيمسح البيانات. الرسالة كانت في الصندوق قبل المسح، فمش المفروض
      // ترجع لوحدها — ولو رجعت، يبقى ده بالظبط السلوك اللي بنشيله.
      final DateTime installedAt = DateTime(2026, 12, 12, 8, 0);
      await (await db.database).delete('app_meta');
      final InboxMessage injected = InboxMessage(
        sender: 'CIB',
        body:
            'CIB: تم خصم مبلغ 250.00 EGP من بطاقتك المنتهية بـ 6520 لدى '
            'CARREFOUR. الرصيد المتاح 4750.00 EGP',
        receivedAt: installedAt.add(const Duration(minutes: 2)),
      );
      final _FakeInbox inbox = _FakeInbox(<InboxMessage>[injected]);

      final InboxImportSummary launch = await InboxBacklogImporter(
        store: db,
        source: inbox,
        firstInstallTime: () async => installedAt,
      ).importNewSinceLastRun(now: installedAt.add(const Duration(minutes: 5)));
      expect(launch.saved, 1, reason: 'الرسالة وصلت بعد التثبيت، فهي جديدة');
      expect(await db.getTransactions(), hasLength(1));

      // مسح البيانات من جوه التطبيق.
      await db.clearAllForTesting();
      expect(await db.getTransactions(), isEmpty);

      // فتح جديد: الصندوق لسه فيه نفس الرسالة، لكنها أقدم من المسح.
      final InboxImportSummary afterWipe =
          await InboxBacklogImporter(
            store: db,
            source: inbox,
            firstInstallTime: () async => installedAt,
          ).importNewSinceLastRun(
            now: installedAt.add(const Duration(minutes: 40)),
          );
      expect(
        afterWipe.saved,
        0,
        reason: 'الرسالة اللي قبل المسح مش بترجع لوحدها',
      );
      expect(await db.getTransactions(), isEmpty);
    },
  );

  test('the old-messages button imports the backlog, reports the real count, '
      'and a second press adds nothing', () async {
    final DateTime yesterday = DateTime.now().subtract(const Duration(days: 1));
    final String repeated = _debit('120.00', 'CARREFOUR');
    final _FakeInbox inbox = _FakeInbox(<InboxMessage>[
      InboxMessage(sender: 'NBE', body: repeated, receivedAt: yesterday),
      InboxMessage(
        sender: 'NBE',
        body: _debit('240.00', 'TALABAT'),
        receivedAt: yesterday.add(const Duration(minutes: 2)),
      ),
      InboxMessage(
        sender: 'NBE',
        body: _debit('360.00', 'AMAZON'),
        receivedAt: yesterday.add(const Duration(minutes: 4)),
      ),
      // نفس الرسالة الأولى تاني، بفارق ثواني: المفروض تتجاهل كمكررة.
      InboxMessage(
        sender: 'NBE',
        body: repeated,
        receivedAt: yesterday.add(const Duration(seconds: 10)),
      ),
      // مش رسالة بنكية: بتتجاهل ومش بتتحسب معاملة.
      InboxMessage(
        sender: 'NBE',
        body: _otp,
        receivedAt: yesterday.add(const Duration(minutes: 6)),
      ),
    ]);
    final InboxBacklogImporter importer = InboxBacklogImporter(
      store: db,
      source: inbox,
    );

    final InboxImportSummary first = await importer.importBacklog();
    expect(first.scanned, 5);
    expect(first.saved, 3);
    expect(first.duplicates, 1);
    expect(first.notBank, 1);
    expect(await db.getTransactions(), hasLength(3));

    final String message = oldSmsImportMessage(first);
    expect(
      message,
      contains('3'),
      reason: 'الرسالة لازم تقول الرقم الحقيقي اللي دخل: $message',
    );
    expect(
      message,
      contains('1'),
      reason: 'واللي كان متسجل قبل كده كمان: $message',
    );

    // الضغط التاني: مفيش أي تكرار.
    final InboxImportSummary second = await importer.importBacklog();
    expect(second.saved, 0, reason: 'الضغط التاني مايضيفش حاجة');
    expect(second.duplicates, 4);
    expect(
      await db.getTransactions(),
      hasLength(3),
      reason: 'السجل فضل 3 معاملات بعد الضغط التاني',
    );
    expect(
      oldSmsImportMessage(second),
      contains('مفيش جديد'),
      reason: 'الرسالة التانية لازم تقول إن مفيش جديد',
    );
  });

  test(
    'the manual import does not let the archive back in on the next launch',
    () async {
      // أول فتح بعد المسح: العلامة اتثبتت على دلوقتي.
      final InboxBacklogImporter importer = InboxBacklogImporter(
        store: db,
        source: _FakeInbox(<InboxMessage>[
          InboxMessage(
            sender: 'NBE',
            body: _debit('120.00', 'CARREFOUR'),
            receivedAt: DateTime.now().subtract(const Duration(days: 30)),
          ),
        ]),
      );
      await importer.importNewSinceLastRun();
      expect(await db.getTransactions(), isEmpty);

      // المستخدم دوس الزر فدخلت رسالة قديمة.
      final InboxImportSummary manual = await importer.importBacklog();
      expect(manual.saved, 1);
      expect(await db.getTransactions(), hasLength(1));

      // فتح جديد بعدها: القديمة مايفتحهاش تاني لوحدها.
      final InboxImportSummary next = await importer.importNewSinceLastRun(
        now: DateTime.now(),
      );
      expect(next.saved, 0);
      expect(await db.getTransactions(), hasLength(1));
    },
  );

  test('a v4 database upgrades to v5 with an empty app_meta table', () async {
    final Directory dir = Directory.systemTemp.createTempSync('wallet_v5_');
    final String path = '${dir.path}/upgrade_v5.db';
    addTearDown(() => dir.deleteSync(recursive: true));

    final Database before = await databaseFactory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 4,
        onCreate: (Database db, int version) async {
          await db.execute('''
            CREATE TABLE accounts (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              bank_name TEXT NOT NULL,
              account_type TEXT NOT NULL,
              last4 TEXT NOT NULL,
              balance REAL NOT NULL,
              closed_at TEXT
            )
          ''');
          await db.execute('''
            CREATE TABLE transactions (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              account_id INTEGER,
              title TEXT NOT NULL,
              type TEXT NOT NULL,
              amount REAL NOT NULL,
              category TEXT NOT NULL,
              raw_sms TEXT NOT NULL,
              source_sender TEXT,
              received_at TEXT,
              dedupe_key TEXT UNIQUE,
              created_at TEXT NOT NULL
            )
          ''');
          await db.insert('accounts', <String, Object?>{
            'bank_name': 'NBE',
            'account_type': 'bank_account',
            'last4': '1234',
            'balance': 5000.0,
          });
        },
      ),
    );
    await before.close();

    final Database upgraded = await databaseFactory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 5,
        onUpgrade: (Database db, int oldVersion, int newVersion) async {
          if (oldVersion < 5) await DatabaseService.createAppMeta(db);
        },
      ),
    );
    addTearDown(upgraded.close);

    expect(await upgraded.getVersion(), 5);
    final List<Map<String, Object?>> meta = await upgraded.query('app_meta');
    expect(
      meta,
      isEmpty,
      reason: 'مفيش علامة استيراد، فالصندوق القديم بيفضل أرشيف بعد الترقية',
    );
    expect(
      (await upgraded.query('accounts')).single['balance'],
      5000.0,
      reason: 'الترقية مالمستش بيانات المستخدم',
    );
  });

  test(
    'an import outcome is counted as saved, duplicate or not bank',
    () async {
      // الطبقة اللي الحساب بيعتمد عليها: processIncomingSms بيرجّع النتيجة
      // نفسها اللي الاستيراد بيعدّها.
      final String sms = _debit('120.00', 'CARREFOUR');
      final DateTime when = DateTime(2026, 12, 12, 8, 0);
      expect(
        await db.importSms(
          'NBE',
          sms,
          receivedAt: when,
          isHistoricalImport: true,
        ),
        InboxImportOutcome.saved,
      );
      expect(
        await db.importSms(
          'NBE',
          sms,
          receivedAt: when,
          isHistoricalImport: true,
        ),
        InboxImportOutcome.duplicate,
      );
      expect(
        await db.importSms('NBE', _otp, receivedAt: when),
        InboxImportOutcome.rejected,
      );
    },
  );
}
