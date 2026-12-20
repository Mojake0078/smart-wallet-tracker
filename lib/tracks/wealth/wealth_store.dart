// تخزين الثروة: جداول المسار كلها، بجداولها الخاصة.
//
// كل جدول هنا اسمه بيبدأ بـ`ora_wealth_`، فمفيش عمود أو جدول مشترك بيتلمس،
// ومفيش تعديل في `onCreate`/`onUpgrade` بتاع قاعدة البيانات المشتركة. الجداول
// بتتعمل أول مرة الشاشة تفتح (`CREATE TABLE IF NOT EXISTS`).
//
// مفيش هنا أي عمود لسعر جاي من برّه: التطبيق محلي بالكامل. سعر جرام الذهب
// اللي بيتحسب بيه الذهب والزكاة هو رقم المستخدم نفسه، وبيتخزن مع تاريخ كتابته
// في `ora_wealth_settings` عشان الشاشة تقول «كتبته أنت يوم كذا».
library;

import 'package:sqflite/sqflite.dart';

import '../../main.dart' show DatabaseService;

/// أصل يدخّله المستخدم: نقد زيادة، عقار، شهادات، أو أي حاجة تانية.
class ManualAsset {
  const ManualAsset({
    required this.id,
    required this.kind,
    required this.name,
    required this.valueEgp,
    this.note,
  });

  final int id;

  /// `cash` | `real_estate` | `certificates` | `other`.
  final String kind;
  final String name;
  final double valueEgp;
  final String? note;
}

/// ذهب بالجرام والعيار. قيمته بتتحسب بسعر الجرام اللي المستخدم كتبه.
class GoldHolding {
  const GoldHolding({
    required this.id,
    required this.karat,
    required this.grams,
    this.note,
  });

  final int id;
  final int karat;
  final double grams;
  final String? note;
}

/// فاتورة صاغة: صورة مربوطة بأرقام مكتوبة بإيد المستخدم.
///
/// التطبيق مابيقراش الفاتورة: الصورة بتتحفظ مع الصف، والمبلغ والوزن والعيار
/// بيكتبهم هو. الصورة بتتحفظ كملف جانب قاعدة البيانات، والصف بيشيل مسارها.
class GoldPurchase {
  const GoldPurchase({
    required this.id,
    required this.amountEgp,
    required this.grams,
    required this.karat,
    required this.at,
    this.photoPath,
    this.makingCharge,
    this.note,
  });

  final int id;
  final double amountEgp;
  final double grams;
  final int karat;
  final DateTime at;
  final String? photoPath;
  final double? makingCharge;
  final String? note;
}

/// سعر الجرام اللي المستخدم كتبه، ومعاه تاريخ الكتابة.
///
/// `perGram24` = سعر جرام عيار 24 بالجنيه. العيارات التانية بتتحسب منه
/// بالنسبة (21/24 …)، والحساب ده بيتقال على الشاشة.
class GoldRate {
  const GoldRate({required this.perGram24, required this.enteredAt});

  final double perGram24;
  final DateTime enteredAt;

  /// سعر جرام عيار معيّن، محسوب من سعر 24.
  double perGram(int karat) => perGram24 * karat / 24;
}

/// لقطة يومية لصافي الثروة، عشان «اتجاهه» يبقى رقم حقيقي مش كلام.
class WealthSnapshot {
  const WealthSnapshot({
    required this.day,
    required this.netEgp,
    required this.assetsEgp,
    required this.debtsEgp,
  });

  final String day;
  final double netEgp;
  final double assetsEgp;
  final double debtsEgp;
}

class WealthStore {
  WealthStore({DatabaseService? database}) : _database = database;

  final DatabaseService? _database;
  DatabaseService get _db => _database ?? DatabaseService.instance;

  bool _created = false;

  static const String _assets = 'ora_wealth_assets';
  static const String _gold = 'ora_wealth_gold';
  static const String _purchases = 'ora_wealth_purchases';
  static const String _settings = 'ora_wealth_settings';
  static const String _snapshots = 'ora_wealth_snapshots';
  static const String _zakatChoice = 'ora_wealth_zakat_choice';

  /// مفاتيح الإعدادات.
  static const String keyGoldRate = 'gold_rate_24';
  static const String keyGoldRateAt = 'gold_rate_24_at';

  Future<Database> get _databaseHandle async {
    final Database db = await _db.database;
    if (!_created) {
      await createTables(db);
      _created = true;
    }
    return db;
  }

  /// بينشئ جداول المسار. عام عشان الاختبارات تنادي عليه لو حبت.
  static Future<void> createTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $_assets (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        kind TEXT NOT NULL,
        name TEXT NOT NULL,
        value_egp REAL NOT NULL,
        note TEXT,
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $_gold (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        karat INTEGER NOT NULL,
        grams REAL NOT NULL,
        note TEXT,
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $_purchases (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        amount_egp REAL NOT NULL,
        grams REAL NOT NULL,
        karat INTEGER NOT NULL,
        photo_path TEXT,
        making_charge REAL,
        note TEXT,
        at TEXT NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $_settings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $_snapshots (
        day TEXT PRIMARY KEY,
        net_egp REAL NOT NULL,
        assets_egp REAL NOT NULL,
        debts_egp REAL NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $_zakatChoice (
        asset_key TEXT PRIMARY KEY,
        included INTEGER NOT NULL
      )
    ''');
  }

  /// بيفضّي جداول المسار. للاختبارات بس: كل ملف اختبار بيشارك قاعدة البيانات
  /// في نفس العملية، فبيانات اختبار بتفضل شايفة للي بعده.
  Future<void> clearAllForTesting() async {
    final Database db = await _databaseHandle;
    for (final String table in <String>[
      _assets,
      _gold,
      _purchases,
      _settings,
      _snapshots,
      _zakatChoice,
    ]) {
      await db.delete(table);
    }
  }

  // ——— أصول يدوية ———

  Future<List<ManualAsset>> assets() async {
    final Database db = await _databaseHandle;
    final List<Map<String, Object?>> rows =
        await db.query(_assets, orderBy: 'id');
    return rows
        .map((Map<String, Object?> row) => ManualAsset(
              id: (row['id'] as num).toInt(),
              kind: '${row['kind']}',
              name: '${row['name']}',
              valueEgp: (row['value_egp'] as num).toDouble(),
              note: row['note'] as String?,
            ))
        .toList();
  }

  Future<int> addAsset({
    required String kind,
    required String name,
    required double valueEgp,
    String? note,
    DateTime? now,
  }) async {
    final Database db = await _databaseHandle;
    return db.insert(_assets, <String, Object?>{
      'kind': kind,
      'name': name,
      'value_egp': valueEgp,
      'note': note,
      'created_at': (now ?? DateTime.now()).toIso8601String(),
    });
  }

  Future<void> deleteAsset(int id) async {
    final Database db = await _databaseHandle;
    await db.delete(_assets, where: 'id = ?', whereArgs: <Object?>[id]);
  }

  // ——— ذهب ———

  Future<List<GoldHolding>> gold() async {
    final Database db = await _databaseHandle;
    final List<Map<String, Object?>> rows =
        await db.query(_gold, orderBy: 'karat DESC, id');
    return rows
        .map((Map<String, Object?> row) => GoldHolding(
              id: (row['id'] as num).toInt(),
              karat: (row['karat'] as num).toInt(),
              grams: (row['grams'] as num).toDouble(),
              note: row['note'] as String?,
            ))
        .toList();
  }

  Future<int> addGold({
    required int karat,
    required double grams,
    String? note,
    DateTime? now,
  }) async {
    final Database db = await _databaseHandle;
    return db.insert(_gold, <String, Object?>{
      'karat': karat,
      'grams': grams,
      'note': note,
      'created_at': (now ?? DateTime.now()).toIso8601String(),
    });
  }

  Future<void> deleteGold(int id) async {
    final Database db = await _databaseHandle;
    await db.delete(_gold, where: 'id = ?', whereArgs: <Object?>[id]);
  }

  // ——— فواتير الصاغة ———

  Future<List<GoldPurchase>> purchases() async {
    final Database db = await _databaseHandle;
    final List<Map<String, Object?>> rows =
        await db.query(_purchases, orderBy: 'at DESC, id DESC');
    return rows.map((Map<String, Object?> row) {
      return GoldPurchase(
        id: (row['id'] as num).toInt(),
        amountEgp: (row['amount_egp'] as num).toDouble(),
        grams: (row['grams'] as num).toDouble(),
        karat: (row['karat'] as num).toInt(),
        photoPath: row['photo_path'] as String?,
        makingCharge: (row['making_charge'] as num?)?.toDouble(),
        note: row['note'] as String?,
        at: DateTime.parse('${row['at']}'),
      );
    }).toList();
  }

  Future<int> addPurchase({
    required double amountEgp,
    required double grams,
    required int karat,
    required DateTime at,
    String? photoPath,
    double? makingCharge,
    String? note,
    DateTime? now,
  }) async {
    final Database db = await _databaseHandle;
    return db.insert(_purchases, <String, Object?>{
      'amount_egp': amountEgp,
      'grams': grams,
      'karat': karat,
      'photo_path': photoPath,
      'making_charge': makingCharge,
      'note': note,
      'at': at.toIso8601String(),
      'created_at': (now ?? DateTime.now()).toIso8601String(),
    });
  }

  Future<void> deletePurchase(int id) async {
    final Database db = await _databaseHandle;
    await db.delete(_purchases, where: 'id = ?', whereArgs: <Object?>[id]);
  }

  // ——— إعدادات (سعر الذهب اللي كتبه) ———

  Future<GoldRate?> goldRate() async {
    final Database db = await _databaseHandle;
    final List<Map<String, Object?>> rows = await db.query(
      _settings,
      where: 'key IN (?, ?)',
      whereArgs: <Object?>[keyGoldRate, keyGoldRateAt],
    );
    double? rate;
    DateTime? at;
    for (final Map<String, Object?> row in rows) {
      if ('${row['key']}' == keyGoldRate) {
        rate = double.tryParse('${row['value']}');
      } else {
        at = DateTime.tryParse('${row['value']}');
      }
    }
    if (rate == null || rate <= 0 || at == null) return null;
    return GoldRate(perGram24: rate, enteredAt: at);
  }

  Future<void> saveGoldRate(double perGram24, {DateTime? now}) async {
    final Database db = await _databaseHandle;
    final DateTime at = now ?? DateTime.now();
    await db.insert(
      _settings,
      <String, Object?>{
        'key': keyGoldRate,
        'value': perGram24.toString(),
        'updated_at': at.toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    await db.insert(
      _settings,
      <String, Object?>{
        'key': keyGoldRateAt,
        'value': at.toIso8601String(),
        'updated_at': at.toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ——— اختيارات الزكاة ———

  /// اختيارات الزكاة المحفوظة: مفتاح السطر ← داخل الوعاء ولا لأ.
  ///
  /// بنحفظ الاختيار نفسه (مش «مشال» بس) عشان السطر اللي نوعه مش زكوي
  /// افتراضيًا يبقى المستخدم قادر يدخّله لو حب، من غير ما الافتراضي يتلغي.
  Future<Map<String, bool>> zakatChoices() async {
    final Database db = await _databaseHandle;
    final List<Map<String, Object?>> rows = await db.query(_zakatChoice);
    final Map<String, bool> out = <String, bool>{};
    for (final Map<String, Object?> row in rows) {
      out['${row['asset_key']}'] = (row['included'] as num).toInt() != 0;
    }
    return out;
  }

  Future<void> setZakatChoice(String assetKey, bool included) async {
    final Database db = await _databaseHandle;
    await db.insert(
      _zakatChoice,
      <String, Object?>{
        'asset_key': assetKey,
        'included': included ? 1 : 0,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ——— لقطات يومية ———

  Future<void> saveSnapshot(WealthSnapshot snapshot, {DateTime? now}) async {
    final Database db = await _databaseHandle;
    await db.insert(
      _snapshots,
      <String, Object?>{
        'day': snapshot.day,
        'net_egp': snapshot.netEgp,
        'assets_egp': snapshot.assetsEgp,
        'debts_egp': snapshot.debtsEgp,
        'created_at': (now ?? DateTime.now()).toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<WealthSnapshot>> snapshots({int limit = 60}) async {
    final Database db = await _databaseHandle;
    final List<Map<String, Object?>> rows =
        await db.query(_snapshots, orderBy: 'day DESC', limit: limit);
    return rows
        .map((Map<String, Object?> row) => WealthSnapshot(
              day: '${row['day']}',
              netEgp: (row['net_egp'] as num).toDouble(),
              assetsEgp: (row['assets_egp'] as num).toDouble(),
              debtsEgp: (row['debts_egp'] as num).toDouble(),
            ))
        .toList();
  }
}
