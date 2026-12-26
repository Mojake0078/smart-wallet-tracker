// ترحيل عناوين الصفوف القديمة: بيغيّر الصف بس لما العنوان المحفوظ يكون بالظبط
// اللي القاعدة القديمة كانت هتكتبه لنفس نص الرسالة. أي حاجة تانية — عنوان
// عدّله بإيده، عنوان فاضي، أو صف مالوش مرسل محفوظ — بتفضل زي ما هي.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/legacy_title.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_isolation.dart';

const String _nbeAtm =
    'تم خصم مبلغ 2,500.00 جم من حسابك رقم ***4512 بتاريخ 10/12/2026 الساعة 14:30 سحب نقدي من ماكينة ATM فرع الهرم. رصيدك المتاح هو 18,450.00 جم.';
const String _cibAtm =
    'تم سحب مبلغ EGP 2000.00 من بطاقة الخصم المباشر المنتهية بـ **8765 من CIB NASR CITY BR في 08/01/26 20:49 ، الرصيد المتاح EGP 10500.50';
const String _carrefour =
    'Your Credit Card ending with 6520 was used for EGP 1,240.50 at CARREFOUR EGYPT on 10-DEC-2026 18:20. Available credit limit is EGP 48,759.50.';
const String _johnDoe =
    'تم خصم مبلغ EGP 100.00 من حساب ********1234 عبر شبكة المدفوعات اللحظية (IPN) بتاريخ 05-01-2026 14:30 إلى JOHN DOE برقم مرجعي FT26005ABCD3';
const String _amazonRefund =
    'لقد تم رد EGP450.00 على بطاقتكم الائتمانية المنتهية بـ# 4321 من Amazon Marketplace.';
const String _mashreqNoName = 'تم خصم مبلغ EGP 120.00 من حسابك # ******3091';
const String _vfcashToPhone =
    'تم تحويل مبلغ 500.00 جنيه لرقم 01012345678 بنجاح، مصاريف الخدمة 1 جنيه. رصيدك الحالي في فودافون كاش هو 2699.00 جنيه.';
const String _depositFromPhone =
    'تم إيداع مبلغ 5,000.00 جم في حسابك رقم ***4512 من رقم 01098765432 بتاريخ 12/12/2026. رصيدك المتاح 23,450.00 جم.';

Future<String> _newDbPath() async {
  final Directory dir = await Directory.systemTemp.createTemp('swt_backfill_');
  return '${dir.path}/old.db';
}

/// v5 = v4 + app_meta. نفس الأعمدة اللي التطبيق بيفتحها، مكتوبة هنا بالإيد
/// عشان الاختبار يبدأ من قاعدة قديمة حقيقية مش من الـschema الحالي.
Future<void> _createV5(String path) async {
  final Database db = await openDatabase(
    path,
    version: 5,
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
      await db.execute('''
      CREATE TABLE custom_categories (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE,
        icon_code INTEGER,
        parent TEXT,
        created_at TEXT NOT NULL
      )
    ''');
      await db.execute('''
      CREATE TABLE app_meta (key TEXT PRIMARY KEY, value TEXT NOT NULL)
    ''');
    },
  );
  await db.close();
}

/// v4: نفس الحاجة من غير app_meta — الطريق اللي حد جاي من إصدار قديم بيمشي فيه.
Future<void> _createV4(String path) async {
  final Database db = await openDatabase(
    path,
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
      await db.execute('''
      CREATE TABLE custom_categories (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE,
        icon_code INTEGER,
        parent TEXT,
        created_at TEXT NOT NULL
      )
    ''');
    },
  );
  await db.close();
}

Future<int> _insertOldRow(
  Database db, {
  required String title,
  required String body,
  String? sender,
  String type = 'debit',
  String category = 'مصاريف عامة',
}) async {
  return db.insert('transactions', <String, Object?>{
    'title': title,
    'type': type,
    'amount': 100.0,
    'category': category,
    'raw_sms': body,
    'source_sender': sender,
    'created_at': '2026-12-10T10:00:00.000',
  });
}

Future<Map<String, Object?>?> _row(String path, int id) async {
  final Database db = await openDatabase(path);
  final List<Map<String, Object?>> rows = await db.query(
    'transactions',
    where: 'id = ?',
    whereArgs: <Object?>[id],
  );
  await db.close();
  return rows.isEmpty ? null : rows.first;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  group('the frozen rule is still the old rule', () {
    // الأرقام دي هي نفسها اللي اختبارات 1.2.0 كانت بتتوقعها بالحرف. لو حد
    // «نضّف» الدالة المجمّدة، الاختبار ده بيمسكها قبل ما الترحيل يغلط.
    test('it reproduces the titles the old parser wrote', () {
      expect(legacyTitleFor(_cibAtm, 'cib')!.title, 'CIB NASR CITY BR');
      expect(legacyTitleFor(_nbeAtm, 'nbe')!.title, 'ماكينة ATM فرع الهرم');
      expect(legacyTitleFor(_carrefour, 'cib')!.title, 'CARREFOUR EGYPT');
      expect(legacyTitleFor(_johnDoe, 'cib')!.title, 'JOHN DOE');
      expect(legacyTitleFor(_amazonRefund, 'cib')!.title, 'Amazon Marketplace');
      // القاعدة القديمة كانت بتاخد «فودافون كاش هو 2699.00 جنيه» كاسم تاجر من
      // آخر الرسالة. ده بالظبط اللي العنوان الجديد بيتصلحه، والاختبار بيثبّته
      // عشان يفضل معروف إن ده كان السلوك.
      expect(
        legacyTitleFor(_vfcashToPhone, 'vf-cash')!.title,
        'فودافون كاش هو 2699.00 جنيه',
      );
    });

    test('a row with no stored sender has no answer, so it is skipped', () {
      expect(legacyTitleFor(_mashreqNoName, null), isNull);
      expect(legacyTitleFor(_mashreqNoName, '  '), isNull);
    });

    test('the number is not handed back as a merchant name', () {
      // رسالة مفيهاش اسم تاجر: القاعدة القديمة كانت بتحط الرقم كعنوان،
      // والعنوان الجديد بيقول «تحويل إلى الرقم» بنفسه، فالرقم مش اسم تاجر.
      const String onlyNumber =
          'تم تحويل مبلغ 500.00 جنيه لرقم 01012345678 بنجاح.';
      final LegacyTitle legacy = legacyTitleFor(onlyNumber, 'vf-cash')!;
      expect(legacy.title, '01012345678');
      expect(legacy.namedParty, isNull);
    });
  });

  test(
    'a v5 database gets its old rows relabelled, and only the untouched ones',
    () async {
      final String path = await _newDbPath();
      await _createV5(path);
      final Database db = await openDatabase(path);
      final int autoAtm = await _insertOldRow(
        db,
        title: 'ماكينة ATM فرع الهرم',
        body: _nbeAtm,
        sender: 'nbe',
      );
      final int edited = await _insertOldRow(
        db,
        title: 'سحب من الماكينة',
        body: _nbeAtm,
        sender: 'nbe',
      );
      final int noSender = await _insertOldRow(
        db,
        title: 'NBE',
        body: _mashreqNoName,
      );
      final int blank = await _insertOldRow(
        db,
        title: '',
        body: _nbeAtm,
        sender: 'nbe',
      );
      final int merchant = await _insertOldRow(
        db,
        title: 'CARREFOUR',
        body: _carrefour,
        sender: 'cib',
        category: 'طعام وبقالة',
      );
      final int deposit = await _insertOldRow(
        db,
        title: '01098765432',
        body: _depositFromPhone,
        sender: 'nbe',
        type: 'credit',
        category: 'دخل واسترداد',
      );
      await db.close();

      final app.DatabaseService service =
          await app.DatabaseService.openForTesting(path: path);
      await service.closeForTesting();

      expect((await _row(path, autoAtm))!['title'], 'سحب ATM');
      expect((await _row(path, autoAtm))!['category'], 'سحب ATM');
      expect(
        (await _row(path, edited))!['title'],
        'سحب من الماكينة',
        reason: 'عنوان كتبه بإيده، مينفعش يتغيّر',
      );
      expect(
        (await _row(path, noSender))!['title'],
        'NBE',
        reason: 'مفيش مرسل محفوظ، فمفيش دليل نغيّر بيه',
      );
      expect(
        (await _row(path, blank))!['title'],
        '',
        reason: 'عنوان فاضي معناه واحد فضّاه، ويفضل فاضي',
      );
      expect((await _row(path, merchant))!['title'], 'CARREFOUR');
      expect((await _row(path, deposit))!['title'], 'إيداع من 01098765432');
      // الإيداع من رقم بيتصنّف «تحويلات» زي أي رسالة فيها رقم، وده نفس اللي
      // الصفوف الجديدة بتاخده.
      expect((await _row(path, deposit))!['category'], 'تحويلات');
    },
  );

  test('the counts land in app_meta, and a second run does nothing', () async {
    final String path = await _newDbPath();
    await _createV5(path);
    final Database db = await openDatabase(path);
    await _insertOldRow(
      db,
      title: 'ماكينة ATM فرع الهرم',
      body: _nbeAtm,
      sender: 'nbe',
    );
    await _insertOldRow(
      db,
      title: 'سحب من الماكينة',
      body: _nbeAtm,
      sender: 'nbe',
    );
    await _insertOldRow(db, title: 'NBE', body: _mashreqNoName);
    await db.close();

    final app.DatabaseService service =
        await app.DatabaseService.openForTesting(path: path);
    final Database opened = await service.database;
    final List<Map<String, Object?>> marker = await opened.query(
      'app_meta',
      where: 'key = ?',
      whereArgs: <Object?>[app.DatabaseService.labelsBackfillKey],
    );
    expect(marker, hasLength(1));
    expect(marker.first['value'].toString(), contains('changed=1'));
    expect(marker.first['value'].toString(), contains('kept=1'));
    expect(marker.first['value'].toString(), contains('no_sender=1'));

    // تشغيل تاني بنفس القاعدة: صفر تغييرات، ومفيش صف بيتلمس.
    final Map<String, int> second =
        await app.DatabaseService.backfillOperationLabels(opened);
    expect(second['changed'], 0);
    await service.closeForTesting();
  });

  test('a v4 database runs 4 to 5 to 6 in order', () async {
    final String path = await _newDbPath();
    await _createV4(path);
    final Database db = await openDatabase(path);
    await _insertOldRow(
      db,
      title: 'ماكينة ATM فرع الهرم',
      body: _nbeAtm,
      sender: 'nbe',
    );
    await db.close();

    final app.DatabaseService service =
        await app.DatabaseService.openForTesting(path: path);
    final Database opened = await service.database;

    // 4 -> 5: app_meta اتعمل.
    final List<Map<String, Object?>> meta = await opened.rawQuery(
      "SELECT name FROM sqlite_master WHERE type='table' AND name='app_meta'",
    );
    expect(meta, hasLength(1));

    // 5 -> 6: الصف القديم اتغيّر، والعلامة اتكتبت.
    final List<Map<String, Object?>> rows = await opened.query(
      'transactions',
      columns: <String>['title'],
    );
    expect(rows.single['title'], 'سحب ATM');
    final List<Map<String, Object?>> marker = await opened.query(
      'app_meta',
      where: 'key = ?',
      whereArgs: <Object?>[app.DatabaseService.labelsBackfillKey],
    );
    expect(marker, hasLength(1));
    await service.closeForTesting();
  });
}
