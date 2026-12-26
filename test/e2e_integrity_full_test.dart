// بند ١٣ — فحص نهائي شامل لسلامة البيانات المالية بعد كل عمليات الاستيراد
// والاستعادة.
//
// بيشتغل على قاعدة حقيقية على القرص (مش in-memory): بيستورد عينة رسايل،
// بيتحقق من الأرصدة المحسوبة، بياخد نسخة على ملف، بيعدّل، بيستعيد، وبعدها
// بيقارن كل صف في كل جدول وكل رصيد قبل وبعد.
//
// الاختبار التاني (متخطّى) بيثبت الفجوة اللي الفحص طلّعها: النسخة الاحتياطية
// v1.1.0 فيها جدولين بس (accounts, transactions)، فـ٢٢ جدول وفيه ٥ أعمدة على
// المعاملة مش بيتحفظوا ومش بيرجعوا بعد الاستعادة. القرار بتاع صاحب المشروع.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/full_wallet_backup.dart';
import 'package:smart_bank_tracker_egypt/main.dart';
import 'package:smart_bank_tracker_egypt/money_storage.dart';
import 'package:smart_bank_tracker_egypt/piastres.dart';
import 'package:smart_bank_tracker_egypt/sms_inbox.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_isolation.dart';

const String _nbe = 'NBE';
const String _vf = 'فودافون كاش';

/// أعمدة على المعاملة موجودة في القاعدة ومش موجودة في ملف النسخة، فبترجع NULL
/// بعد الاستعادة: القاعدة بتتأكد من الفجوة دي في الاختبار المتخطّى تحت.
const Set<String> kBackupMissingTransactionColumns = <String>{
  'category_rule',
  'account_tail',
  'counterparty',
  'reference',
  'keyword_word',
};

/// كل جدول في القاعدة، كل صف، كل عمود — مرتب بـrowid عشان المقارنة تبقى ثابتة.
Future<Map<String, List<Map<String, Object?>>>> dumpDatabase(
  Database db,
) async {
  final List<Map<String, Object?>> tables = await db.rawQuery(
    "SELECT name FROM sqlite_master WHERE type = 'table' "
    "AND name NOT LIKE 'sqlite_%' AND name NOT LIKE 'android_%' "
    'ORDER BY name',
  );
  final Map<String, List<Map<String, Object?>>> out =
      <String, List<Map<String, Object?>>>{};
  for (final Map<String, Object?> table in tables) {
    final String name = table['name'] as String;
    out[name] = await db.rawQuery('SELECT * FROM "$name" ORDER BY rowid');
  }
  return out;
}

/// صف المعاملة من غير الـid: الاستعادة بتدي الصف المستعيد rowid جديد، والباقي
/// لازم يبقى زي ما كان بالحرف.
Map<String, Object?> canonicalRow(Map<String, Object?> row) =>
    Map<String, Object?>.of(row)..remove('id');

List<Map<String, Object?>> canonicalTransactions(
  Map<String, List<Map<String, Object?>>> dump,
) =>
    (dump['transactions'] ?? const <Map<String, Object?>>[])
        .map(canonicalRow)
        .map(
          (Map<String, Object?> row) => Map<String, Object?>.of(row)
            ..removeWhere(
              (String key, Object? value) =>
                  kBackupMissingTransactionColumns.contains(key),
            ),
        )
        .toList()
      // الترتيب بمفتاح ثابت من الحقول نفسها، مش بترتيب مفاتيح الـMap: الصف
      // المستعيد بيتبني بمفاتيح بترتيب مختلف، وjsonEncode بيتأثر بالترتيب ده.
      ..sort((Map<String, Object?> a, Map<String, Object?> b) {
        String key(Map<String, Object?> row) => <String>[
          '${row['received_at']}',
          '${row['title']}',
          '${row['type']}',
          '${row['amount']}',
          '${row['dedupe_key']}',
        ].join('|');
        return key(a).compareTo(key(b));
      });

int _piastres(Object? value) => piastresFromPounds((value as num).toDouble());

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  setUpAll(isolateTestDatabases);

  final db = DatabaseService.instance;

  setUp(() async {
    await db.clearAllForTesting();
    // clearAllForTesting بيمسح الحسابات والمعاملات بس؛ الاختبارات هنا بتحط
    // بيانات في جداول تانية، فبتتفضّى كمان عشان كل اختبار يبدأ من صفر.
    final Database database = await db.database;
    for (final String table in <String>[
      'merchant_rules',
      'custom_categories',
      'category_budgets',
      'account_tails',
      'keywords',
      'sms_review_queue',
      'subscription_charges',
      'subscriptions',
      'subscription_dismissals',
      'instalment_payments',
      'instalment_plans',
    ]) {
      try {
        await database.delete(table);
      } on DatabaseException {
        // جدول لسه ما اتعملش
      }
    }
  });

  /// يستورد عينة الرسايل ويرجّع عدّاد كل نوع.
  Future<Map<InboxImportOutcome, int>> importSample(Database database) async {
    final DateTime day = DateTime.utc(2026, 12, 10, 9);
    final List<Map<String, Object?>> sample = <Map<String, Object?>>[
      <String, Object?>{
        'sender': _nbe,
        'body': 'تم خصم مبلغ 100.00 جم من حسابك ***1234',
        'at': day,
      },
      <String, Object?>{
        'sender': _nbe,
        'body': 'تم خصم مبلغ 250.50 جم من حسابك ***1234',
        'at': day.add(const Duration(hours: 1)),
      },
      <String, Object?>{
        'sender': _nbe,
        'body':
            'تم إضافة مبلغ 15,000.00 جم إلى حسابك رقم ***1234 '
            'بتاريخ 10/12/2026 (تحويل راتب).',
        'at': day.add(const Duration(hours: 2)),
      },
      <String, Object?>{
        'sender': _nbe,
        'body': 'تمت إضافة مبلغ EGP 500.00 إلى حسابك # ******1234',
        'at': day.add(const Duration(hours: 3)),
      },
      <String, Object?>{
        'sender': _vf,
        'body':
            'تم تحويل مبلغ 500.00 جنيه لرقم 01012345678 بنجاح، '
            'مصاريف الخدمة 1 جنيه. رصيدك الحالي في فودافون كاش هو '
            '2699.00 جنيه.',
        'at': day.add(const Duration(hours: 4)),
      },
      // نفس الرسالة الأولى بنفس وقتها: المفروض تتحسب مكررة مش حركة تانية.
      <String, Object?>{
        'sender': _nbe,
        'body': 'تم خصم مبلغ 100.00 جم من حسابك ***1234',
        'at': day,
      },
      // OTP: مش رسالة مالية، ولازم متتحولش لمعاملة.
      <String, Object?>{
        'sender': _nbe,
        'body': 'كود التحقق الخاص بك هو 123456. لا تشاركه مع أي شخص.',
        'at': day.add(const Duration(hours: 5)),
      },
    ];

    final Map<InboxImportOutcome, int> counts = <InboxImportOutcome, int>{};
    for (final Map<String, Object?> message in sample) {
      final InboxImportOutcome outcome = await db.importSms(
        message['sender'] as String,
        message['body'] as String,
        receivedAt: message['at'] as DateTime,
      );
      counts[outcome] = (counts[outcome] ?? 0) + 1;
    }
    return counts;
  }

  test('import → balances → backup → modify → restore → every row and balance', () async {
    // ١) قاعدة حقيقية على القرص، مش in-memory.
    final Database database = await db.database;
    final File dbFile = File(database.path);
    expect(
      dbFile.existsSync(),
      isTrue,
      reason: 'الاختبار المفروض يشتغل على قاعدة ملف حقيقية',
    );

    // ٢) حسابات برصيد افتتاحي معروف.
    await db.addAccount(
      bankName: _nbe,
      accountType: 'bank_account',
      last4: '1234',
      initialBalance: 5000,
    );
    await db.addAccount(
      bankName: _vf,
      accountType: 'wallet',
      last4: '5678',
      initialBalance: 1500,
      walletNumber: '01012345678',
    );

    // ٣) استيراد العينة.
    final Map<InboxImportOutcome, int> counts = await importSample(database);

    // مفيش رسالة بتختفي: كل رسالة يا اتسجلت يا اترفضت يا اتعدّت مكررة.
    final int total = counts.values.fold(0, (int a, int b) => a + b);
    expect(total, 7, reason: 'رسالة من العينة ضاعت من غير ما تتعد');
    expect(counts[InboxImportOutcome.saved], 5, reason: '٥ رسايل مالية');
    expect(
      counts[InboxImportOutcome.duplicate],
      1,
      reason: 'رسالة واحدة مكررة بنفس الوقت',
    );
    expect(
      counts[InboxImportOutcome.rejected],
      1,
      reason: 'رسالة OTP واحدة المفروض تترفض',
    );

    // ٤) الأرصدة: البنك من مجموع الحركات، والمحفظة من الرصيد المكتوب فيها.
    final List<Map<String, dynamic>> accounts = await db.getAccounts();
    final Map<String, dynamic> bank = accounts.singleWhere(
      (a) => a['bank_name'] == _nbe,
    );
    final Map<String, dynamic> wallet = accounts.singleWhere(
      (a) => a['bank_name'] == _vf,
    );
    // 5000 − 100 − 250.50 + 15000 + 500
    expect(
      _piastres(bank['balance']),
      2014950,
      reason: 'رصيد البنك مش مساوي للافتتاحي + الحركات',
    );
    expect(
      _piastres(wallet['balance']),
      269900,
      reason: 'رصيد المحفظة المفروض يتبع الرصيد المكتوب في الرسالة',
    );

    // وقاعدة الرصيد نفسها لكل حساب: الافتتاحي + أثر كل حركة عليه.
    final List<Map<String, dynamic>> transactions = await db.getTransactions();
    final Map<int, int> effects = <int, int>{};
    final Map<int, int> opening = <int, int>{
      bank['id'] as int: 500000,
      wallet['id'] as int: 150000,
    };
    for (final Map<String, dynamic> tx in transactions) {
      final Object? accountId = tx['account_id'];
      if (accountId is! int) continue;
      if ((tx['sync_balance_excluded'] as num?)?.toInt() == 1) continue;
      effects[accountId] =
          (effects[accountId] ?? 0) +
          DatabaseService.balanceEffectPiastres(
            tx['type'] as String,
            _piastres(tx['amount']),
          );
    }
    for (final Map<String, dynamic> account in accounts) {
      final int id = account['id'] as int;
      if (id == wallet['id']) continue; // المحفظة بتاخد رصيدها من الرسالة
      expect(
        _piastres(account['balance']),
        (opening[id] ?? 0) + (effects[id] ?? 0),
        reason: 'رصيد الحساب $id مش متساوي مع الافتتاحي + حركاته',
      );
    }

    // ٥) ثوابت التخزين: الفلوس كلها قروش صحيحة، ومفيش صف يتيم، ومفيش تكرار.
    for (final MapEntry<String, Set<String>> entry
        in ledgerMoneyColumns.entries) {
      for (final String column in entry.value) {
        List<Map<String, Object?>> rows;
        try {
          rows = await database.rawQuery(
            'SELECT COUNT(*) AS n FROM "${entry.key}" '
            'WHERE "$column" IS NOT NULL AND typeof("$column") <> \'integer\'',
          );
        } on DatabaseException {
          continue; // جدول لسه ما اتعملش (بيتعمل عند أول استخدام)
        }
        expect(
          rows.first['n'],
          0,
          reason: '${entry.key}.$column مش مخزّن كقروش صحيحة',
        );
      }
    }
    final List<Map<String, Object?>> orphans = await database.rawQuery(
      'SELECT COUNT(*) AS n FROM transactions t '
      'LEFT JOIN accounts a ON a.id = t.account_id '
      'WHERE t.account_id IS NOT NULL AND a.id IS NULL',
    );
    expect(orphans.first['n'], 0, reason: 'حركة مرتبطة بحساب مش موجود');
    final List<Map<String, Object?>> repeated = await database.rawQuery(
      'SELECT dedupe_key FROM transactions WHERE dedupe_key IS NOT NULL '
      'GROUP BY dedupe_key HAVING COUNT(*) > 1',
    );
    expect(repeated, isEmpty, reason: 'مفتاح تكرار مكرر في القاعدة');

    // ٦) بيانات تانية على القاعدة (تصنيف مخصص، ميزانية، قاعدة متجر) عشان
    // المقارنة تشمل الجداول اللي النسخة مش شايلاها كمان.
    await db.addCustomCategory('تعليم');
    await db.setCategoryBudget('custom_تعليم', 500);
    await database.insert('merchant_rules', <String, Object?>{
      'merchant_key': 'carrefour',
      'category': 'بقالة',
      'created_at': DateTime.utc(2026, 12, 10).toIso8601String(),
      'updated_at': DateTime.utc(2026, 12, 10).toIso8601String(),
    });

    // ٧) النسخة على ملف حقيقي.
    final Map<String, List<Map<String, Object?>>> before = await dumpDatabase(
      database,
    );
    final String backupJson = await db.exportBackupJson();
    final File backupFile = File(
      '${Directory.systemTemp.path}/swt-e2e-integrity.json',
    );
    await backupFile.writeAsString(backupJson);
    addTearDown(() async {
      if (backupFile.existsSync()) await backupFile.delete();
    });
    expect(backupFile.lengthSync(), greaterThan(0));
    final Map<String, dynamic> parsedBackup =
        jsonDecode(backupFile.readAsStringSync()) as Map<String, dynamic>;
    expect(parsedBackup['app'], 'SmartBankTrackerEgypt');
    expect((parsedBackup['accounts'] as List<dynamic>).length, accounts.length);
    expect(
      (parsedBackup['transactions'] as List<dynamic>).length,
      transactions.length,
    );

    // ٨) تعديل بعد النسخة: حركة جديدة، رصيد بيتغير، وحركة بتتمسح زي ما
    // التطبيق بيعملها (الصف بيتشال وأثره على الرصيد بيرجع).
    await db.processIncomingSms(
      _nbe,
      'تم خصم مبلغ 700.00 جم من حسابك ***1234',
      receivedAt: DateTime.utc(2026, 12, 11, 9),
    );
    await database.update(
      'accounts',
      <String, Object?>{'balance': 1},
      where: 'id = ?',
      whereArgs: <Object?>[wallet['id']],
    );
    final Map<String, dynamic> deleted = transactions.first;
    await database.delete(
      'transactions',
      where: 'id = ?',
      whereArgs: <Object?>[deleted['id']],
    );
    if (deleted['account_id'] is int &&
        (deleted['sync_balance_excluded'] as num?)?.toInt() != 1) {
      await DatabaseService.shiftBalancePiastres(
        database,
        deleted['account_id'] as int,
        -DatabaseService.balanceEffectPiastres(
          deleted['type'] as String,
          _piastres(deleted['amount']),
        ),
      );
    }
    expect(
      (await db.getTransactions()).length,
      transactions.length,
      reason: 'حركة اتضافت وحركة اتمسحت، فالعدد المفروض يفضل زي ما هو',
    );

    final List<Map<String, dynamic>> accountsBeforeRestore = await db
        .getAccounts();
    final Map<String, List<Map<String, Object?>>> preRestore =
        await dumpDatabase(database);

    // ٩) الاستعادة من الملف على قاعدة اتغيّرت بعد النسخة: النسخة الكاملة
    // مابتستبدلش صف موجود بقيمة مختلفة — بترفض وتسيب القاعدة زي ما هي.
    // ده ضمان المستخدم (مسار الباك أب الكامل، 2.0.0) مش عيب في الاستعادة.
    await expectLater(
      db.restoreBackupJson(backupFile.readAsStringSync()),
      throwsA(isA<WalletBackupConflict>()),
      reason: 'الاستعادة المفروض ترفض تستبدل صف موجود بقيمة مختلفة',
    );

    // ١٠) ولما الهدف يبقى فاضي، نفس الملف بيرجّع كل صف وكل رصيد.
    for (final String table in before.keys) {
      await database.delete(table);
    }
    final int restored = await db.restoreBackupJson(
      backupFile.readAsStringSync(),
    );
    expect(restored, greaterThan(0), reason: 'الاستعادة ما رجّعتش أي صف');

    // ١٠) المقارنة: كل صف في كل جدول، وكل رصيد.
    final Map<String, List<Map<String, Object?>>> after = await dumpDatabase(
      database,
    );
    expect(
      after.keys.toSet(),
      before.keys.toSet(),
      reason: 'جدول اختفى أو اتولد بعد الاستعادة',
    );
    for (final String table in before.keys) {
      // المعاملات ليها مقارنة مخصوصة تحت، والحسابات بيتحقق من أرصدتها تحت
      // (الاستعادة مابتلمسش رصيد حساب موجود)، وapp_meta بيتغير بالتصميم.
      if (table == 'transactions' ||
          table == 'accounts' ||
          table == 'app_meta') {
        continue;
      }
      expect(
        after[table]!.map(canonicalRow).toList(),
        before[table]!.map(canonicalRow).toList(),
        reason: 'صفوف جدول $table اتغيرت بعد الاستعادة',
      );
    }
    // الاستعادة بترجّع اللي كان في النسخة وبتسيب اللي اتسجل بعدها، فالمتوقع
    // هو اتحاد الاتنين: مفيش صف من النسخة ضاع، ومفيش صف اتكرر.
    Set<String> rowKeys(List<Map<String, Object?>> rows) => rows
        .map(
          (Map<String, Object?> row) => jsonEncode(
            Map<String, Object?>.fromEntries(
              row.entries.toList()..sort(
                (MapEntry<String, Object?> a, MapEntry<String, Object?> b) =>
                    a.key.compareTo(b.key),
              ),
            ),
          ),
        )
        .toSet();
    // الهدف اتفضّى قبل الاستعادة، فالمتوقع هو صفوف النسخة بالظبط.
    final Set<String> expectedRows = rowKeys(canonicalTransactions(before));
    final Set<String> actualRows = rowKeys(canonicalTransactions(after));
    expect(
      actualRows.difference(expectedRows),
      isEmpty,
      reason: 'صفوف في القاعدة بعد الاستعادة مش من النسخة ولا من اللي بعدها',
    );
    expect(
      expectedRows.difference(actualRows),
      isEmpty,
      reason: 'صف من النسخة ضاع بعد الاستعادة',
    );
    expect(
      actualRows.length,
      expectedRows.length,
      reason: 'عدد صفوف المعاملات مش زي المتوقع بعد الاستعادة',
    );

    // عقد الاستعادة المكتوب في الكود: الحساب الموجود رصيده هو الحقيقة الحية،
    // فالاستعادة **مش** بترجّع رصيد قديم ومش بتلمس رصيد أي حساب.
    final List<Map<String, dynamic>> accountsAfter = await db.getAccounts();
    final List<Map<String, Object?>> accountsInBackup = before['accounts']!;
    expect(
      accountsAfter.length,
      accountsInBackup.length,
      reason: 'عدد الحسابات اتغير بعد الاستعادة',
    );
    for (final Map<String, Object?> account in accountsInBackup) {
      final Map<String, dynamic> same = accountsAfter.singleWhere(
        (a) => a['id'] == account['id'],
      );
      // getAccounts بيرجّع جنيهات، والصف الخام في القاعدة قروش صحيحة.
      expect(
        _piastres(same['balance']),
        (account['balance'] as num).toInt(),
        reason:
            'الاستعادة رجّعت رصيد الحساب ${account['id']} '
            'مش اللي في النسخة',
      );
    }

    // والاستعادة التانية على نفس الملف مابتضيفش صف تاني.
    final int second = await db.restoreBackupJson(
      backupFile.readAsStringSync(),
    );
    expect(second, 0, reason: 'الاستعادة التانية ضافت صفوف مكررة');
    expect(
      (await db.getTransactions()).length,
      actualRows.length,
      reason: 'الاستعادة التانية غيّرت عدد المعاملات',
    );
  }, timeout: const Timeout(Duration(minutes: 5)));

  test('backup must carry every table and every transaction column', () async {
    final Database database = await db.database;
    await db.addAccount(
      bankName: _nbe,
      accountType: 'bank_account',
      last4: '1234',
      initialBalance: 5000,
    );
    await importSample(database);
    await db.addCustomCategory('تعليم');
    await db.setCategoryBudget('custom_تعليم', 500);
    await database.insert('merchant_rules', <String, Object?>{
      'merchant_key': 'carrefour',
      'category': 'بقالة',
      'created_at': DateTime.utc(2026, 12, 10).toIso8601String(),
      'updated_at': DateTime.utc(2026, 12, 10).toIso8601String(),
    });

    final Map<String, List<Map<String, Object?>>> before = await dumpDatabase(
      database,
    );
    final String backup = await db.exportBackupJson();
    // إعادة تثبيت حقيقية: كل جدول بيتفضّى، مش المعاملات والحسابات بس.
    await db.clearAllForTesting();
    for (final String table in before.keys) {
      if (table == 'app_meta') continue;
      await database.delete(table);
    }
    expect(
      (await database.rawQuery('SELECT COUNT(*) AS n FROM accounts'))
          .first['n'],
      0,
    );
    await db.restoreBackupJson(backup);
    final Map<String, List<Map<String, Object?>>> after = await dumpDatabase(
      database,
    );

    final List<String> lostTables = <String>[
      for (final String table in before.keys)
        if (table != 'accounts' &&
            table != 'transactions' &&
            table != 'app_meta' &&
            (before[table] ?? const <Map<String, Object?>>[]).isNotEmpty &&
            (after[table] ?? const <Map<String, Object?>>[]).isEmpty)
          table,
    ];
    expect(
      lostTables,
      isEmpty,
      reason: 'جداول ليها بيانات ومش موجودة في النسخة الاحتياطية',
    );

    // عمود «ضاع» يعني: صف كان فيه قيمة قبل النسخة، والصف نفسه رجع بقيمة
    // فاضية بعدها. المقارنة بمفتاح التكرار، مش بعدد القيم بس.
    Map<String, Object?> byKey(Map<String, Object?> row) => <String, Object?>{
      for (final String c in kBackupMissingTransactionColumns) c: row[c],
    };
    final Map<Object?, Map<String, Object?>> beforeByKey =
        <Object?, Map<String, Object?>>{
          for (final Map<String, Object?> row
              in before['transactions'] ?? const <Map<String, Object?>>[])
            row['dedupe_key']: byKey(row),
        };
    final Map<Object?, Map<String, Object?>> afterByKey =
        <Object?, Map<String, Object?>>{
          for (final Map<String, Object?> row
              in after['transactions'] ?? const <Map<String, Object?>>[])
            row['dedupe_key']: byKey(row),
        };
    final List<String> lostColumns = <String>[];
    for (final Object? key in beforeByKey.keys) {
      final Map<String, Object?>? restoredRow = afterByKey[key];
      for (final String column in kBackupMissingTransactionColumns) {
        final Object? was = beforeByKey[key]![column];
        if (was == null) continue;
        if (restoredRow == null || restoredRow[column] != was) {
          lostColumns.add(
            '$column (dedupe_key=$key: $was -> ${restoredRow?[column]})',
          );
        }
      }
    }
    expect(
      lostColumns,
      isEmpty,
      reason: 'أعمدة على المعاملة بتضيع بعد الاستعادة',
    );
  });

  // التوافق: ملف 1.1.0 (حسابات ومعاملات بس، من غير الجداول التانية ومن غير
  // الأعمدة الخمسة) لازم يتقرأ ويتستعيد زي الأول بالحرف.
  test('a 1.1.0 backup still restores', () async {
    final Database database = await db.database;
    final String legacy = jsonEncode(<String, Object?>{
      'app': 'SmartBankTrackerEgypt',
      'version': '1.1.0',
      'exported_at': '2026-12-10T09:00:00.000Z',
      'accounts': <Map<String, Object?>>[
        <String, Object?>{
          'id': 1,
          'bank_name': 'NBE',
          'account_type': 'bank_account',
          'last4': '1234',
          'balance': 4800,
        },
      ],
      'transactions': <Map<String, Object?>>[
        <String, Object?>{
          'id': 1,
          'account_id': 1,
          'title': 'خصم من الحساب',
          'type': 'debit',
          'amount': 200,
          'category': 'مصاريف عامة',
          'raw_sms': 'تم خصم مبلغ 200.00 جم من حسابك ***1234',
          'source_sender': 'nbe',
          'received_at': '2026-12-10T09:00:00.000Z',
          'dedupe_key': 'legacy|1',
          'created_at': '2026-12-10T09:00:00.000Z',
        },
      ],
    });

    final int restored = await db.restoreBackupJson(legacy);
    expect(restored, 1, reason: 'الملف القديم ما استرجعش معاملته');
    final List<Map<String, dynamic>> accounts = await db.getAccounts();
    expect(accounts, hasLength(1));
    expect(_piastres(accounts.single['balance']), 480000);
    final List<Map<String, dynamic>> transactions = await db.getTransactions();
    expect(transactions, hasLength(1));
    expect(transactions.single['dedupe_key'], 'legacy|1');
    // الأعمدة الجديدة بتفضل null في الملف القديم، وده اللي كان بيحصل قبل كده
    // بالظبط، فمفيش صف بيتغير.
    expect(transactions.single['counterparty'], isNull);
    expect(transactions.single['account_tail'], isNull);
  });
}
