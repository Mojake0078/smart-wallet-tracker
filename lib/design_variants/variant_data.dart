// بيانات النسخ التلاتة: نفس الحسابات ونفس الصفوف، مقروءة من قاعدة التطبيق
// نفسه بعد ما الرسايل الحقيقية تتقري بالـparser بتاعه.
//
// الغرض إن المقارنة تبقى عادلة: نفس الأرقام، نفس الأسماء، نفس الترتيب في
// التلاتة. اللي بيتغيّر هو الشكل بس.
//
// المبالغ بتتعدّي كلها من `formatMoney`، والحسابات والتصنيفات بتتقرا من نفس
// ملفات التطبيق (bank_directory و bank_card_theme و categories) — مفيش جدول
// أسماء تاني هنا.
import 'package:flutter/foundation.dart';

import '../bank_card_theme.dart';
import '../bank_directory.dart';
import '../categories.dart';
import '../main.dart' show DatabaseService;
import '../money_format.dart';

const List<String> kArabicWeekdays = <String>[
  'الإثنين',
  'الثلاثاء',
  'الأربعاء',
  'الخميس',
  'الجمعة',
  'السبت',
  'الأحد',
];

const List<String> kArabicMonths = <String>[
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

String arabicWeekdayName(DateTime day) => kArabicWeekdays[day.weekday - 1];

String arabicMonthName(DateTime day) => kArabicMonths[day.month - 1];

String arabicDateLine(DateTime day) =>
    '${arabicWeekdayName(day)} ${day.day} ${arabicMonthName(day)}';

/// مبلغ من غير علامة العملة، من نفس الدالة اللي كل شاشة في التطبيق بتستخدمها.
String moneyNoCurrency(num value, {bool decimals = true}) =>
    formatMoney(value, withCurrency: false, decimals: decimals);

/// علامة العملة اللي التطبيق بيكتبها.
const String kMoneySuffix = 'ج.م';

/// حساب واحد زي ما الشاشة محتاجاه.
@immutable
class VariantAccount {
  const VariantAccount({
    required this.id,
    required this.rawName,
    required this.name,
    required this.type,
    required this.last4,
    required this.balance,
    required this.monogram,
    required this.themeId,
    required this.bankNumber,
  });

  final int id;
  final String rawName;
  final String name;
  final String type;
  final String last4;
  final double balance;
  final String monogram;
  final String themeId;
  final int? bankNumber;

  bool get isCreditCard => type == 'credit_card';

  /// كارت البنك: نفس تعريف الهوية اللي الشاشة الحالية بتستخدمه.
  BankCardTheme get card => cardThemeFor(themeId);

  String get tailLine => last4.isEmpty ? name : '$name • $last4';

  factory VariantAccount.fromRow(Map<String, dynamic> row) {
    final String raw = '${row['bank_name'] ?? ''}'.trim();
    final BankEntry? entry = bankEntryFor(raw);
    return VariantAccount(
      id: (row['id'] as num).toInt(),
      rawName: raw,
      name: entry?.nameAr ?? raw,
      type: '${row['account_type'] ?? ''}',
      last4: '${row['last4'] ?? ''}',
      balance: (row['balance'] as num?)?.toDouble() ?? 0,
      monogram: entry?.monogram ?? '',
      themeId: bankThemeIdFor(raw),
      bankNumber: entry?.number,
    );
  }
}

/// حركة واحدة زي ما الشاشة محتاجاها.
@immutable
class VariantTx {
  const VariantTx({
    required this.id,
    required this.title,
    required this.type,
    required this.amount,
    required this.categoryId,
    required this.at,
    required this.accountId,
    required this.sender,
  });

  final int id;
  final String title;
  final String type;
  final double amount;
  final String categoryId;
  final DateTime at;
  final int? accountId;
  final String sender;

  bool get isCredit => type == 'credit';

  bool get isTransfer => type == 'transfer';

  AppCategory get category => categoryFor(categoryId);

  /// المبلغ بعلامته: الدخل موجب والمصروف سالب، والتحويل من غير علامة
  /// (نفس اللي شاشة «كل العمليات» بتعمله).
  String get signedAmount {
    if (isTransfer) return moneyNoCurrency(amount);
    return '${isCredit ? '+' : '-'}${moneyNoCurrency(amount)}';
  }

  factory VariantTx.fromRow(Map<String, dynamic> row) {
    final String stamp =
        '${row['received_at'] ?? row['created_at'] ?? ''}';
    return VariantTx(
      id: (row['id'] as num).toInt(),
      title: '${row['title'] ?? ''}'.trim(),
      type: '${row['type'] ?? ''}',
      amount: (row['amount'] as num?)?.toDouble() ?? 0,
      categoryId: '${row['category'] ?? ''}',
      at: DateTime.tryParse(stamp) ?? DateTime(2026, 12, 16),
      accountId: (row['account_id'] as num?)?.toInt(),
      sender: '${row['source_sender'] ?? ''}',
    );
  }
}

/// يوم واحد في القايمة: صفوفه ومجموعها.
@immutable
class VariantDay {
  const VariantDay({required this.day, required this.rows, required this.net});

  final DateTime day;
  final List<VariantTx> rows;

  /// مجموع اليوم: الدخل موجب والمصروف سالب.
  final double net;
}

/// كل اللي الشاشات التلاتة بتقراه من التطبيق.
@immutable
class VariantData {
  const VariantData({
    required this.accounts,
    required this.rows,
    required this.now,
  });

  final List<VariantAccount> accounts;
  final List<VariantTx> rows;

  /// الساعة اللي الشاشات بتتقري عليها. مثبّتة في اللقطات، عشان الأرقام
  /// ما تتحركش مع اليوم اللي بيتشغّل فيه الاختبار.
  final DateTime now;

  static Future<VariantData> load({required DateTime now}) async {
    final DatabaseService db = DatabaseService.instance;
    final List<Map<String, dynamic>> accountRows = await db.getAccounts();
    final List<Map<String, dynamic>> txRows = await db.getTransactions();
    return VariantData(
      accounts: accountRows.map(VariantAccount.fromRow).toList(),
      rows: txRows.map(VariantTx.fromRow).toList(),
      now: now,
    );
  }

  Iterable<VariantTx> get _thisMonth => rows.where((VariantTx t) =>
      t.at.year == now.year && t.at.month == now.month);

  double get monthSpend => _thisMonth
      .where((VariantTx t) => !t.isCredit && !t.isTransfer)
      .fold<double>(0, (double s, VariantTx t) => s + t.amount);

  double get monthIncome => _thisMonth
      .where((VariantTx t) => t.isCredit)
      .fold<double>(0, (double s, VariantTx t) => s + t.amount);

  double get monthTransfers => _thisMonth
      .where((VariantTx t) => t.isTransfer)
      .fold<double>(0, (double s, VariantTx t) => s + t.amount);

  int get monthTxCount => _thisMonth.length;

  double get todaySpend => rows
      .where((VariantTx t) =>
          !t.isCredit &&
          !t.isTransfer &&
          t.at.year == now.year &&
          t.at.month == now.month &&
          t.at.day == now.day)
      .fold<double>(0, (double s, VariantTx t) => s + t.amount);

  int get daysInMonth => DateTime(now.year, now.month + 1, 0).day;

  /// الأيام اللي فاضلة في الشهر، بالنهاردة.
  int get daysLeft => daysInMonth - now.day + 1;

  /// الفلوس الكاش المتاحة في الحسابات المرتبطة (من غير بطاقات الائتمان،
  /// زي `calculateCashBalance` في التطبيق).
  double get cashBalance => accounts
      .where((VariantAccount a) => !a.isCreditCard)
      .fold<double>(0, (double s, VariantAccount a) => s + a.balance);

  /// المستحق على بطاقات الائتمان.
  double get creditDue => accounts
      .where((VariantAccount a) => a.isCreditCard)
      .fold<double>(0, (double s, VariantAccount a) => s + a.balance);

  /// اللي فاضل من دخل الشهر بعد اللي اتصرف.
  double get remaining => monthIncome - monthSpend;

  /// نصيب اليوم من الباقي. ده الرقم اللي سؤال «تقدر تصرف كام النهاردة»
  /// بيتقري منه: الباقي على الأيام اللي فاضلة.
  double get dailyAllowance => daysLeft <= 0 ? 0 : remaining / daysLeft;

  /// نسبة اللي اتصرف من دخل الشهر، للشريط.
  double get monthProgress =>
      monthIncome <= 0 ? 0 : (monthSpend / monthIncome).clamp(0.0, 1.0);

  /// نسبة اليوم اللي عدّى من الشهر، لشريط الأيام.
  double get monthElapsed => (now.day / daysInMonth).clamp(0.0, 1.0);

  String accountLine(int? id) {
    if (id == null) return 'من غير حساب';
    for (final VariantAccount account in accounts) {
      if (account.id == id) {
        return account.last4.isEmpty
            ? account.name
            : '${account.name} • ${account.last4}';
      }
    }
    return 'حساب مش موجود';
  }

  /// الصفوف مجمّعة بالأيام، الأحدث الأول.
  List<VariantDay> get days {
    final Map<DateTime, List<VariantTx>> byDay = <DateTime, List<VariantTx>>{};
    for (final VariantTx row in rows) {
      final DateTime key = DateTime(row.at.year, row.at.month, row.at.day);
      byDay.putIfAbsent(key, () => <VariantTx>[]).add(row);
    }
    final List<DateTime> keys = byDay.keys.toList()
      ..sort((DateTime a, DateTime b) => b.compareTo(a));
    final List<VariantDay> out = <VariantDay>[];
    for (final DateTime key in keys) {
      final List<VariantTx> dayRows = byDay[key]!
        ..sort((VariantTx a, VariantTx b) => b.at.compareTo(a.at));
      out.add(VariantDay(
        day: key,
        rows: dayRows,
        net: dayRows.fold<double>(
            0,
            (double s, VariantTx t) =>
                s + (t.isCredit ? t.amount : (t.isTransfer ? 0 : -t.amount))),
      ));
    }
    return out;
  }

  /// أحدث [count] حركة، للرئيسية.
  List<VariantTx> recent(int count) =>
      rows.length <= count ? rows : rows.sublist(0, count);
}
