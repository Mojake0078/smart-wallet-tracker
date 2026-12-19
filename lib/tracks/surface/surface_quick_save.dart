// تحويل إدخال الودجت لمعاملة حقيقية.
//
// الودجت بيسجّل المبلغ بس (ومعاه الحساب لو المستخدم اختاره)، وبيكتبه في
// طابور على القرص. التسجيل في قاعدة البيانات بيحصل هنا، في التطبيق، عشان
// فيه مكان واحد بيحسب الرصيد وبيصنّف الحركة — الودجت ما بيلمسش القاعدة.
//
// كل إدخال بيتسجل مرة واحدة: مفتاح التكرار فيه معرّف الإدخال نفسه، فلو
// التطبيق قفل في نص التسجيل وفتح تاني، الإدخال ما يتسجلش مرتين.
import 'package:sqflite/sqflite.dart';

import '../../categories.dart';
import '../../money_storage.dart';
import '../../piastres.dart';
import 'surface_store.dart';

/// تصنيف الإدخال السريع: مالوش متجر يتصنّف بيه، فبيروح على التصنيف العام.
/// الاسم ده هو اللي المحلّل بيرجعه للحركة اللي ملهاش متجر، و`categoryFor`
/// بيعرفه.
const String kQuickSaveExpenseCategory = 'مصاريف عامة';
const String kQuickSaveIncomeCategory = 'دخل';

/// النص اللي بيتحفظ في `raw_sms` للإدخالات اللي مصدرها الودجت، عشان
/// المعاملة تتقرا في ورقتها وتعرف إنها مش رسالة بنك.
const String kQuickSaveSourceNote = 'إدخال سريع من ودجت الشاشة الرئيسية';

/// أثر الإدخال على رصيد الحساب: الداخل بيزوّد والمصروف بينقص.
///
/// نفس قاعدة `DatabaseService.balanceEffectOf` في main.dart حرفيًا، ومكتوبة
/// هنا عشان ملف المسار ما يستوردش التطبيق كله. في اختبار بيقارن الاتنين،
/// فلو القاعدة اتغيّرت في مكان، الاختبار بيقع.
double quickSaveBalanceEffect(String type, double amount) {
  if (type == 'credit') return amount;
  if (type == 'transfer') return 0;
  return -amount;
}

/// نتيجة دورة تفريغ الطابور.
class QuickSaveReport {
  const QuickSaveReport({
    this.booked = 0,
    this.alreadyBooked = 0,
    this.dropped = const <String>[],
  });

  /// إدخالات اتسجلت في الدورة دي.
  final int booked;

  /// إدخالات كانت متسجلة قبل كده (نفس المعرّف)، فما اتسجلتش تاني.
  final int alreadyBooked;

  /// إدخالات مش صالحة واتشالت، وسبب كل واحد بالعربي.
  final List<String> dropped;

  bool get isEmpty => booked == 0 && alreadyBooked == 0 && dropped.isEmpty;
}

/// بيفرّغ طابور إدخالات الودجت في قاعدة البيانات.
class QuickSaveDrainer {
  QuickSaveDrainer({
    required this.database,
    required this.files,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final Database database;
  final SurfaceFiles files;
  final DateTime Function() _clock;

  Future<QuickSaveReport> drain() async {
    final List<PendingQuickSave> pending = await files.readPending();
    if (pending.isEmpty) return const QuickSaveReport();

    final Set<String> handled = <String>{};
    final List<String> dropped = <String>[];
    int booked = 0;
    int already = 0;

    for (final PendingQuickSave entry in pending) {
      final String? problem = _problemWith(entry);
      if (problem != null) {
        handled.add(entry.id);
        dropped.add(problem);
        continue;
      }
      final String dedupeKey = 'quick|${entry.id}';
      try {
        final bool wrote = await _book(entry, dedupeKey);
        handled.add(entry.id);
        if (wrote) {
          booked++;
        } else {
          already++;
        }
      } on DatabaseException {
        // مفتاح التكرار اشتغل: حد تاني سجّل نفس الإدخال في نفس اللحظة.
        handled.add(entry.id);
        already++;
      } catch (_) {
        // قاعدة مقفولة أو خطأ مؤقت: الإدخال بيفضل في الطابور للدورة الجاية
        // بدل ما يضيع.
      }
    }

    await files.removePending(handled);
    return QuickSaveReport(
      booked: booked,
      alreadyBooked: already,
      dropped: dropped,
    );
  }

  Future<bool> _book(PendingQuickSave entry, String dedupeKey) async {
    final List<Map<String, Object?>> existing = await database.query(
      'transactions',
      columns: <String>['id'],
      where: 'dedupe_key = ?',
      whereArgs: <Object?>[dedupeKey],
      limit: 1,
    );
    if (existing.isNotEmpty) return false;

    final DateTime now = _clock();
    final bool income = entry.type == 'credit';
    final String note = entry.note.trim();
    await database.transaction<void>((Transaction txn) async {
      // الحساب اللي اتشال أو اتقفل بعد ما الودجت كتب الإدخال: الإدخال
      // بيتسجل من غير حساب (وبيظهر في «معاملات من غير حساب») بدل ما يضيع.
      int? accountId = entry.accountId;
      if (accountId != null) {
        final List<Map<String, Object?>> rows = await txn.query(
          'accounts',
          columns: <String>['id'],
          where: 'id = ? AND closed_at IS NULL',
          whereArgs: <Object?>[accountId],
          limit: 1,
        );
        if (rows.isEmpty) accountId = null;
      }
      // المبلغ اللي جاي من الودجت بالجنيه، والخزنة بالقرش: التحويل بيحصل
      // هنا مرة واحدة على حدود الخزنة (`insertPounds`)، مش في الشاشة ولا في
      // الودجت. الرصيد تحت بيتحرك بالقرش زي `shiftBalancePiastres` في main.
      await txn.insertPounds(
        'transactions',
        <String, Object?>{
          'account_id': accountId,
          'title': note.isEmpty ? kQuickSaveSourceNote : note,
          'type': entry.type,
          'amount': entry.amount,
          'category':
              income ? kQuickSaveIncomeCategory : kQuickSaveExpenseCategory,
          'raw_sms': kQuickSaveSourceNote,
          'source_sender': null,
          'received_at': entry.createdAt.toIso8601String(),
          'dedupe_key': dedupeKey,
          'created_at': now.toIso8601String(),
          'manual_account_choice': accountId == null ? 0 : 1,
        },
        conflictAlgorithm: ConflictAlgorithm.abort,
      );
      if (accountId != null) {
        // نفس قاعدة أثر الرصيد، بس بالقرش: العمود integer piastres، فإضافة
        // جنيه عليه كانت بتنقص المبلغ ١٠٠ مرة.
        final int effect = piastresFromPounds(
            quickSaveBalanceEffect(entry.type, entry.amount));
        if (effect != 0) {
          await txn.rawUpdate(
            'UPDATE accounts SET balance = balance + ? WHERE id = ?',
            <Object?>[effect, accountId],
          );
        }
      }
    });
    return true;
  }

  /// اللي بيخلي الإدخال مش صالح، أو `null` لو صالح.
  String? _problemWith(PendingQuickSave entry) {
    if (entry.type != 'debit' && entry.type != 'credit') {
      return 'إدخال بنوع مش معروف اتشال';
    }
    if (!entry.amount.isFinite || entry.amount <= 0) {
      return 'إدخال بمبلغ مش صالح اتشال';
    }
    // الخزنة بالقرش: مبلغ أقل من قرش بيتحوّل لصفر، ومعاملة صفر مش حركة —
    // بتتشال بدل ما تتسجل. ونفس الشيء للمبلغ اللي برّه حدود الخزنة: لو
    // اتساب كان التحويل بيرمي في كل دورة، والإدخال يفضل في الطابور للأبد.
    if (_amountPiastres(entry.amount) == null) {
      return 'إدخال بمبلغ مش صالح اتشال';
    }
    return null;
  }

  /// مبلغ الإدخال بالقرش، أو `null` لو صفر أو برّه حدود الخزنة.
  int? _amountPiastres(double pounds) {
    try {
      final int piastres = piastresFromPounds(pounds);
      return piastres <= 0 ? null : piastres;
    } on FormatException {
      return null;
    } on RangeError {
      return null;
    }
  }
}

/// التصنيف اللي الإدخال السريع بيروح عليه، بيتأكد إنه تصنيف معروف للتطبيق.
bool quickSaveCategoryMatchesKind(String category, {required bool income}) {
  final AppCategory resolved = categoryFor(category);
  return income
      ? resolved.kind == CategoryKind.income
      : resolved.kind == CategoryKind.expense;
}
