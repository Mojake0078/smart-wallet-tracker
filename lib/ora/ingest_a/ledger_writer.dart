// تسجيل الإدخال في دفتر التطبيق.
//
// الطبقة دي هي الحد بين شغلي وبين قاعدة البيانات المشتركة: هي اللي بتكتب صف
// معاملة واحد، وبتزحزح رصيد الحساب بنفس دالة الأثر اللي التطبيق بيستخدمها
// (`DatabaseService.balanceEffectOf`)، وبتقول للمستخدم لما الحركة تكون مسجّلة
// قبل كده بدل ما تسجلها مرتين.
//
// الاختبارات بتستخدم `OraLedger` بواحد مزيّف، فشاشاتي بتتجرّب من غير قاعدة.
library;

import '../../money_storage.dart';
import '../../piastres.dart';
import 'package:sqflite/sqflite.dart';

import '../../main.dart' show DatabaseService;
import 'offline_queue.dart';

/// حركة واحدة جاهزة للتسجيل.
class LedgerEntry {
  const LedgerEntry({
    required this.title,
    required this.type,
    required this.amount,
    required this.categoryId,
    required this.date,
    this.accountId,
    this.accountTail,
    this.rawText = '',
    this.sourceLabel = '',
    this.dedupeKey = '',
  });

  final String title;

  /// 'debit' أو 'credit'.
  final String type;
  final double amount;
  final String categoryId;
  final DateTime date;
  final int? accountId;
  final String? accountTail;
  final String rawText;

  /// من فين الحركة جت: لصق رسالة، استيراد كشف، أو إدخال بإيد.
  final String sourceLabel;

  /// مفتاح التكرار. فاضي معناه إن الحركة بتتسجل من غير فحص تكرار.
  final String dedupeKey;

  Map<String, Object?> toJson() => <String, Object?>{
        'title': title,
        'type': type,
        'amount_piastres': piastresFromPounds(amount),
        'category': categoryId,
        'date': date.toIso8601String(),
        'accountId': accountId,
        'accountTail': accountTail,
        'rawText': rawText,
        'source': sourceLabel,
        'dedupeKey': dedupeKey,
      };

  static LedgerEntry? fromJson(Map<String, Object?> json) {
    final Object? title = json['title'];
    final Object? type = json['type'];
    final Object? cents = json['amount_piastres'];
    final Object? oldAmount = json['amount'];
    final Object? category = json['category'];
    final Object? date = json['date'];
    if (title is! String || type is! String) return null;
    final int amount;
    if (json.containsKey('amount_piastres')) {
      if (cents is! int || cents.abs() > maxStoredPiastres) return null;
      amount = cents;
    } else {
      if (oldAmount is! num) return null;
      try {
        amount = piastresFromPounds(oldAmount);
      } on FormatException {
        return null;
      } on RangeError {
        return null;
      }
    }
    if (category is! String || date is! String) return null;
    final DateTime? parsed = DateTime.tryParse(date);
    if (parsed == null) return null;
    final Object? accountId = json['accountId'];
    return LedgerEntry(
      title: title,
      type: type,
      amount: poundsFromPiastres(amount),
      categoryId: category,
      date: parsed,
      accountId: accountId is num ? accountId.toInt() : null,
      accountTail: json['accountTail'] as String?,
      rawText: (json['rawText'] ?? '').toString(),
      sourceLabel: (json['source'] ?? '').toString(),
      dedupeKey: (json['dedupeKey'] ?? '').toString(),
    );
  }
}

/// نتيجة محاولة التسجيل.
class LedgerResult {
  const LedgerResult({this.transactionId, this.duplicate = false, this.reason});

  /// رقم الصف اللي اتكتب، أو null لو ما اتكتبش.
  final int? transactionId;

  /// الحركة كانت مسجّلة قبل كده، فما اتكتبتش تاني.
  final bool duplicate;

  /// سبب عربي لما التسجيل ما تمّش.
  final String? reason;

  bool get saved => transactionId != null;
}

/// اللي بيسجل الحركة. الشاشات بتشتغل على الواجهة دي.
abstract class OraLedger {
  Future<LedgerResult> write(LedgerEntry entry);
}

const String kDuplicateMovementReason = 'الحركة دي متسجلة قبل كده';

/// التسجيل الحقيقي: صف في جدول المعاملات، والرصيد بيتحرك معاه.
class DatabaseLedger implements OraLedger {
  const DatabaseLedger();

  @override
  Future<LedgerResult> write(LedgerEntry entry) async {
    final Database db = await DatabaseService.instance.database;
    return db.transaction<LedgerResult>((Transaction txn) async {
      if (entry.dedupeKey.isNotEmpty) {
        final List<Map<String, Object?>> existing = await txn.queryPounds(
          'transactions',
          columns: <String>['id'],
          where: 'dedupe_key = ?',
          whereArgs: <Object?>[entry.dedupeKey],
          limit: 1,
        );
        if (existing.isNotEmpty) {
          return const LedgerResult(
              duplicate: true, reason: kDuplicateMovementReason);
        }
      }
      final int id = await txn.insertPounds('transactions', <String, Object?>{
        'account_id': entry.accountId,
        'title': entry.title,
        'type': entry.type,
        'amount': entry.amount,
        'category': entry.categoryId,
        'raw_sms': entry.rawText,
        'received_at': entry.date.toIso8601String(),
        'dedupe_key': entry.dedupeKey.isEmpty ? null : entry.dedupeKey,
        'created_at': DateTime.now().toIso8601String(),
        'manual_account_choice': entry.accountId == null ? 0 : 1,
        'account_tail': entry.accountTail,
      });
      final int? accountId = entry.accountId;
      if (accountId != null) {
        final int delta = DatabaseService.balanceEffectPiastres(
            entry.type, piastresFromPounds(entry.amount));
        await DatabaseService.shiftBalancePiastres(txn, accountId, delta);
      }
      return LedgerResult(transactionId: id);
    });
  }
}

/// حصيلة مزامنة الطابور مرة واحدة.
class QueueSyncReport {
  const QueueSyncReport({
    this.saved = 0,
    this.duplicates = 0,
    this.failed = 0,
    this.purged = 0,
  });

  final int saved;
  final int duplicates;
  final int failed;

  /// عدد الإدخالات اللي اتشالت لأنها عدّت ٧ أيام من غير مزامنة.
  final int purged;

  int get handled => saved + duplicates;
}

/// بيمسح اللي عدّى ٧ أيام، وبعدين بيسجل كل اللي فاضل في الطابور.
///
/// اللي بيتسجل بيتشال من الطابور، واللي فشل بيفضل مكانه لحد المحاولة الجاية —
/// الإدخال ما بيضيعش من الطابور بسبب خطأ في التسجيل.
Future<QueueSyncReport> syncQueuedEntries({
  required OfflineEntryQueue queue,
  required OraLedger ledger,
}) async {
  final QueuePurge purge = await queue.purgeExpired();
  int saved = 0;
  int duplicates = 0;
  int failed = 0;
  for (final QueuedEntry queued in await queue.pending()) {
    final LedgerEntry? entry = LedgerEntry.fromJson(queued.draft);
    if (entry == null) {
      failed++;
      continue;
    }
    try {
      final LedgerResult result = await ledger.write(entry);
      if (result.saved) {
        saved++;
        await queue.remove(queued.id);
      } else if (result.duplicate) {
        duplicates++;
        await queue.remove(queued.id);
      } else {
        failed++;
      }
    } catch (_) {
      failed++;
    }
  }
  return QueueSyncReport(
    saved: saved,
    duplicates: duplicates,
    failed: failed,
    purged: purge.removed.length,
  );
}
