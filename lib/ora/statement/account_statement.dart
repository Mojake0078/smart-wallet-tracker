/// كشف حساب حساب واحد: الدخل والمصروف والحركات بترتيب التاريخ.
///
/// الملف ده ما بيعرفش واجهة ولا `DatabaseService`: بياخد قاعدة بيانات ويرجّع
/// كشف جاهز. الاختبارات بتشغّله على قاعدة حقيقية من غير شاشة، والشاشة بتاخد
/// دالة تحميل فبتتختبر من غير قاعدة.
///
/// الدخل والمصروف بيتحسبوا من `transfer_rules.dart`، نفس اللي شرائح الرئيسية
/// بتقرا منه: التحويل بين حساباته مش دخل ولا مصروف، والاسترداد بيقلّل المصروف
/// بدل ما يزوّد الدخل. لو الكشف حسب لوحده، رقمه كان هيختلف عن رقم الرئيسية على
/// نفس الحساب.
library;

import 'package:sqflite/sqflite.dart';

import '../../transfer_rules.dart';

/// أسماء الشهور العربية بترتيب `DateTime.month`.
const List<String> kStatementMonths = <String>[
  'يناير',
  'فبراير',
  'مارس',
  'أبريل',
  'مايو',
  'يونيو',
  'يوليو',
  'أغسطس',
  'سبتمبر',
  'أكتوبر',
  'نوفمبر',
  'ديسمبر',
];

/// شهر واحد في فلتر الكشف.
class StatementMonth {
  const StatementMonth(this.year, this.month);

  /// الشهر اللي [date] واقع فيه.
  factory StatementMonth.of(DateTime date) =>
      StatementMonth(date.year, date.month);

  final int year;
  final int month;

  /// المفتاح اللي بيتقارن بيه في القاعدة: `2026-07`.
  String get key => '$year-${month.toString().padLeft(2, '0')}';

  /// الاسم اللي المستخدم بيشوفه: «يوليو 2026».
  String get label => '${kStatementMonths[month - 1]} $year';

  @override
  bool operator ==(Object other) =>
      other is StatementMonth && other.year == year && other.month == month;

  @override
  int get hashCode => Object.hash(year, month);

  @override
  String toString() => key;
}

/// يوم الحركة زي ما هو مكتوب في الصف، من غير أي تحويل توقيت.
///
/// التاريخ بيتقري من نص `received_at` (أو `created_at` للصفوف القديمة) بنفس
/// اللي `strftime` في القاعدة بيقراه، عشان تجميع الأيام في الشاشة ما يختلفش
/// عن فلتر الشهر في القاعدة. `DateTime.parse` مع إزاحة `+0200` بيرجّع وقت UTC،
/// فكان ممكن حركة يوم ١ تظهر تحت يوم ٣٠.
DateTime? statementRowDay(Map<String, dynamic> row) {
  final Object? raw = row['received_at'] ?? row['created_at'];
  if (raw == null) return null;
  final Match? match =
      RegExp(r'^(\d{4})-(\d{1,2})-(\d{1,2})').firstMatch(raw.toString().trim());
  if (match == null) return null;
  final int? year = int.tryParse(match.group(1)!);
  final int? month = int.tryParse(match.group(2)!);
  final int? day = int.tryParse(match.group(3)!);
  if (year == null || month == null || day == null) return null;
  if (month < 1 || month > 12 || day < 1 || day > 31) return null;
  return DateTime(year, month, day);
}

/// حركة في الكشف: نفس صف `transactions`، مفيش نسخة تانية منه.
typedef StatementRow = Map<String, dynamic>;

/// التحويل بين حساباته: نوعه `transfer`، أو صف دخل/مصروف الرسالة بتاعته بتقول
/// إنه بين حساباته. الاتنين مش دخل ولا مصروف.
bool isStatementNeutralTransfer(StatementRow row) =>
    row['type'] == 'transfer' || isNeutralTransfer(row);

double _amountOf(StatementRow row) =>
    (row['amount'] as num?)?.toDouble() ?? 0;

/// يوم واحد في الكشف: عنوانه التاريخ، وتحته حركاته.
class StatementDay {
  const StatementDay({required this.day, required this.rows});

  /// `null` للحركة اللي تاريخها مش مقروء — بتظهر في الآخر بعنوان «بدون تاريخ».
  final DateTime? day;

  /// حركات اليوم، الأحدث الأول زي باقي الكشف.
  final List<StatementRow> rows;

  double get income => sumIncome(rows);
  double get expense => sumExpense(rows);
}

/// كشف حساب واحد جاهز للعرض.
class AccountStatement {
  AccountStatement({
    required this.account,
    required this.month,
    required this.rows,
    required this.months,
  });

  /// صف الحساب زي ما هو في `accounts` (الرصيد اللي على الكارت هو ده).
  final StatementRow account;

  /// الشهر المفلتر، أو `null` يعني كل الشهور.
  final StatementMonth? month;

  /// حركات الحساب، الأحدث الأول.
  final List<StatementRow> rows;

  /// الشهور اللي الحساب ده فيه حركات، الأحدث الأول.
  final List<StatementMonth> months;

  int get accountId => (account['id'] as num?)?.toInt() ?? 0;

  String get bankName => (account['bank_name'] ?? '').toString();

  String get accountType => (account['account_type'] ?? '').toString();

  String get last4 => (account['last4'] ?? '').toString();

  double get balance => (account['balance'] as num?)?.toDouble() ?? 0;

  /// اسم الرقم اللي في رأس الشاشة.
  ///
  /// كارت الائتمان رقمه مديونية مش رصيد كاش، فبيتسمّى زي ما الكارت في
  /// الرئيسية بيسمّيه (نفس القواعد، `_buildCardSurface`): «المستحق على الكارت»،
  /// والكارت اللي جاي من إصدار قديم رقمه «حد متاح» مش مديونية، والرصيد
  /// السالب معناه إن له فلوس.
  String get balanceLabel {
    if (accountType != 'credit_card') return 'رصيد الحساب';
    final bool legacyAvailable =
        ((account['legacy_available'] as num?)?.toInt() ?? 0) == 1;
    if (legacyAvailable) return 'الحد الائتماني المتاح';
    return balance < 0 ? 'رصيد دائن على الكارت' : 'المستحق على الكارت';
  }

  double get income => sumIncome(rows);

  double get expense => sumExpense(rows);

  /// صافي الحركة: الدخل ناقص المصروف.
  double get net => income - expense;

  int get count => rows.length;

  bool get isEmpty => rows.isEmpty;

  /// التحويلات بين حساباته: بتظهر في الكشف، ومش داخلة في الدخل ولا المصروف.
  int get transferCount => rows.where(isStatementNeutralTransfer).length;

  double get transferTotal => rows
      .where(isStatementNeutralTransfer)
      .fold<double>(0, (double sum, StatementRow row) => sum + _amountOf(row));

  /// الحركات مجمّعة بالأيام، الأحدث الأول، واللي مالهاش تاريخ في الآخر.
  List<StatementDay> get days {
    final List<StatementDay> out = <StatementDay>[];
    final Map<String, List<StatementRow>> buckets = <String, List<StatementRow>>{};
    final List<String> order = <String>[];
    for (final StatementRow row in rows) {
      final DateTime? day = statementRowDay(row);
      final String key = day == null
          ? ''
          : '${day.year}-${day.month.toString().padLeft(2, '0')}-'
              '${day.day.toString().padLeft(2, '0')}';
      if (!buckets.containsKey(key)) {
        buckets[key] = <StatementRow>[];
        order.add(key);
      }
      buckets[key]!.add(row);
    }
    for (final String key in order) {
      final List<StatementRow> bucket = buckets[key]!;
      out.add(StatementDay(day: statementRowDay(bucket.first), rows: bucket));
    }
    return out;
  }
}

/// الشهور اللي الحساب ده فيه حركات، الأحدث الأول.
Future<List<StatementMonth>> loadStatementMonths(
  DatabaseExecutor db,
  int accountId,
) async {
  final List<Map<String, Object?>> rows = await db.rawQuery(
      "SELECT DISTINCT strftime('%Y-%m', COALESCE(received_at, created_at)) AS m "
      'FROM transactions WHERE account_id = ? AND m IS NOT NULL '
      "AND m >= '2000-01' ORDER BY m DESC",
      <Object?>[accountId]);
  final List<StatementMonth> out = <StatementMonth>[];
  for (final Map<String, Object?> row in rows) {
    final List<String> parts = (row['m'] ?? '').toString().split('-');
    if (parts.length != 2) continue;
    final int? year = int.tryParse(parts[0]);
    final int? month = int.tryParse(parts[1]);
    if (year == null || month == null) continue;
    if (month < 1 || month > 12) continue;
    out.add(StatementMonth(year, month));
  }
  return out;
}

/// كشف حساب واحد: الحساب، وحركاته، وإجمالياتها.
///
/// الترتيب هو نفس ترتيب التطبيق كله: `COALESCE(received_at, created_at)` الأحدث
/// الأول، والمعرّف بيفصل بين الحركتين اللي في نفس الثانية. الفلتر بالشهر في
/// القاعدة مش فوق الصفوف، فالكشف ما بيعتمدش على قد إيه اتحمّل.
Future<AccountStatement> loadAccountStatement(
  DatabaseExecutor db, {
  required int accountId,
  StatementMonth? month,
}) async {
  final List<Map<String, Object?>> accountRows = await db.query(
    'accounts',
    where: 'id = ?',
    whereArgs: <Object?>[accountId],
    limit: 1,
  );
  final StatementRow account = accountRows.isEmpty
      ? <String, dynamic>{'id': accountId}
      : Map<String, dynamic>.from(accountRows.first);

  final String where = month == null
      ? 'account_id = ?'
      : "account_id = ? AND "
          "strftime('%Y-%m', COALESCE(received_at, created_at)) = ?";
  final List<Object?> args = month == null
      ? <Object?>[accountId]
      : <Object?>[accountId, month.key];

  final List<StatementRow> rows = await db.query(
    'transactions',
    where: where,
    whereArgs: args,
    orderBy: 'COALESCE(received_at, created_at) DESC, id DESC',
  );

  return AccountStatement(
    account: account,
    month: month,
    rows: rows,
    months: await loadStatementMonths(db, accountId),
  );
}
