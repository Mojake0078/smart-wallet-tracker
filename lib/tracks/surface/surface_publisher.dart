// نشر أرقام الشهر للودجت.
//
// المصدر هو نفس جدول المعاملات، والحساب هو نفسه اللي الشاشات بتستخدمه
// (`periodTotals` من spending.dart). الحاجة الوحيدة اللي بتتضاف هنا هي
// التنسيق والكتابة في الملف.
//
// وفشل النشر مش سبب لمسح آخر أرقام صحيحة: الملف بيفضل زي ما هو، والودجت
// بيعرض «آخر تحديث» وده اللي بيقول إن الرقم قديم.
import 'package:sqflite/sqflite.dart';

import '../../account_types.dart';
import '../../money_storage.dart';
import '../../spending.dart';
import 'surface_snapshot.dart';
import 'surface_store.dart';

/// منين الأرقام بتتجيب. الواجهة دي عشان الاختبار يشتغل من غير قاعدة حقيقية.
abstract class SurfaceDataSource {
  /// صفوف الشهر اللي فيه [month]، بالشكل اللي `spending.dart` بيقراه.
  Future<List<Map<String, dynamic>>> transactionsInMonth(DateTime month);

  /// الحسابات المفتوحة اللي ورقة الإضافة السريعة بتختار منها.
  Future<List<SurfaceAccount>> openAccounts();
}

/// النسخة الحقيقية: قاعدة التطبيق.
class DatabaseSurfaceDataSource implements SurfaceDataSource {
  DatabaseSurfaceDataSource(this.database);

  final Database database;

  @override
  Future<List<Map<String, dynamic>>> transactionsInMonth(DateTime month) async {
    // نفس شرط الشهر اللي قايمة العمليات بتستخدمه في `_txWhere`، عشان الودجت
    // والشاشة ما يعدّوش شهرين مختلفين.
    final String key =
        '${month.year}-${month.month.toString().padLeft(2, '0')}';
    // `periodTotals` بيقرا المبلغ بالجنيه (زي `getTransactions`)، والخزنة
    // بالقرش. القراءة الخام كانت بترجّع قروش، فإجمالي الشهر في الودجت كان
    // ١٠٠ ضعف الرقم اللي في التطبيق.
    final List<Map<String, Object?>> rows = await database.queryPounds(
      'transactions',
      where: "strftime('%Y-%m', COALESCE(received_at, created_at)) = ?",
      whereArgs: <Object?>[key],
    );
    return rows
        .map((Map<String, Object?> row) => Map<String, dynamic>.from(row))
        .toList();
  }

  @override
  Future<List<SurfaceAccount>> openAccounts() async {
    final List<Map<String, Object?>> rows = await database.query(
      'accounts',
      columns: <String>['id', 'bank_name', 'account_type', 'last4'],
      where: 'closed_at IS NULL',
      orderBy: 'id ASC',
    );
    final List<SurfaceAccount> accounts = <SurfaceAccount>[];
    for (final Map<String, Object?> row in rows) {
      final Object? id = row['id'];
      if (id is! int) continue;
      final String bank = '${row['bank_name'] ?? ''}'.trim();
      final String type = accountTypeLabel('${row['account_type'] ?? ''}');
      final String tail = '${row['last4'] ?? ''}'.trim();
      final List<String> parts = <String>[
        if (bank.isNotEmpty) bank,
        type,
        if (tail.isNotEmpty) tail,
      ];
      accounts.add(SurfaceAccount(id: id, label: parts.join(' · ')));
    }
    return accounts;
  }
}

/// بيحسب وبيعرض ملف الودجت.
class SurfacePublisher {
  SurfacePublisher({
    required this.source,
    required this.files,
    DateTime Function()? clock,
    Future<T> Function<T>(Future<T> Function())? serialize,
  }) : _clock = clock ?? DateTime.now,
       _serialize = serialize;

  final SurfaceDataSource source;
  final SurfaceFiles files;
  final DateTime Function() _clock;
  final Future<T> Function<T>(Future<T> Function())? _serialize;

  /// بيرجع اللي اتنشر، أو `null` لو القراءة فشلت والملف القديم سايب زي ما هو.
  ///
  /// القراءة (شهر كامل + الحسابات) بتحصل جوّه طابور الكتابة، عشان الودجت ما
  /// يعرضش شهر ناقص نص استيراد. الملف نفسه بيتكتب بعد ما الطابور يسيب.
  Future<SurfaceSnapshot?> publish() async {
    final DateTime now = _clock();
    final Future<T> Function<T>(Future<T> Function())? serialize = _serialize;
    if (serialize == null) return _publish(now);
    return serialize<SurfaceSnapshot?>(() => _publish(now));
  }

  Future<SurfaceSnapshot?> _publish(DateTime now) async {
    try {
      final List<Map<String, dynamic>> rows = await source.transactionsInMonth(
        now,
      );
      final PeriodTotals totals = periodTotals(rows, monthDateRange(now));
      final List<SurfaceAccount> accounts = await source.openAccounts();
      final SurfaceSnapshot snapshot = SurfaceSnapshot.fromTotals(
        month: now,
        totals: totals,
        accounts: accounts,
        publishedAt: now,
      );
      await files.writeSnapshot(snapshot);
      return snapshot;
    } catch (_) {
      return null;
    }
  }
}
