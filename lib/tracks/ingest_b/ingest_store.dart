/// آخر المدخلات: قايمة المراجعة ومسار التسجيل اللي التطبيق بيستخدمه.
///
/// المسار ده **مش** دفتر جديد. المدخل الغامض بيتحفظ في `sms_review_queue`
/// (نفس الجدول اللي رسايل البنك الغامضة بتروحه، وبيظهر في نفس الشاشة)،
/// والتسجيل بعد تأكيد المستخدم بيعدي من `createTransactionFromReviewMessage`
/// — نفس الدالة اللي بتكتب في `transactions` وبتعلّم صف المراجعة وبتحدّث
/// الرصيد في ترانزاكشن واحدة. فمفيش صف بيتحفظ في مكان تاني، ومفيش رصيد
/// بيتحرك مرتين.
library;

import 'package:smart_bank_tracker_egypt/main.dart' show DatabaseService;

import '../../review_queue.dart';
import '../../sms_inbox.dart';
import 'draft.dart';
import 'voice_quota.dart';

/// تخزين مفتاح/قيمة في قاعدة التطبيق نفسها (`app_meta`).
class DatabaseMetaStore implements MetaStore {
  DatabaseMetaStore({DatabaseService? database})
      : _database = database ?? DatabaseService.instance;

  final DatabaseService _database;

  @override
  Future<String?> readMeta(String key) => _database.readMeta(key);

  @override
  Future<void> writeMeta(String key, String value) =>
      _database.writeMeta(key, value);
}

/// العمليات اللي الشاشة محتاجاها من التطبيق. الواجهة موجودة عشان الاختبار
/// يشوف بالظبط إيه اللي اتنادى من غير قاعدة بيانات.
abstract class IngestSink {
  /// بيحفظ المدخل في قايمة المراجعة ويرجّع معرّف الصف.
  Future<int> queuePending({
    required IngestSource source,
    required String body,
    required DateTime at,
  });

  /// بيسجّل معاملة من صف مراجعة بعد ما المستخدم يأكد. بيرجّع معرّف المعاملة.
  Future<int> saveConfirmed({
    required int reviewId,
    required IngestDraft draft,
    int? accountId,
  });

  /// عدد اللي مستني مراجعة.
  Future<int> pendingCount();

  /// الحسابات اللي المستخدم يقدر يربط المعاملة بيها.
  Future<List<Map<String, dynamic>>> accounts();
}

/// التنفيذ الحقيقي على قاعدة التطبيق.
class ReviewQueueSink implements IngestSink {
  ReviewQueueSink({DatabaseService? database})
      : _database = database ?? DatabaseService.instance;

  final DatabaseService _database;

  /// صف المراجعة لمصدر واحد: المرسل بيسجّل مصدر المدخل، والنص بيتخزن زي ما
  /// هو. معرّف الصف (`message_key`) بيتولد من النص ووقته، فمحاولة الحفظ
  /// المكررة لنفس المدخل ما بتعملش صف تاني.
  InboxSms _row(IngestSource source, String body, DateTime at) => InboxSms(
        sender: source.arabicLabel,
        body: body,
        receivedAt: at.toIso8601String(),
        parts: 1,
        source: 'ora_ingest_b',
      );

  @override
  Future<int> queuePending({
    required IngestSource source,
    required String body,
    required DateTime at,
  }) async {
    final InboxSms row = _row(source, body, at);
    await _database.quarantineRejectedMessages(<InboxSms>[row]);
    final List<ReviewMessage> pending = await _database.pendingReviewMessages();
    for (final ReviewMessage message in pending) {
      if (message.messageKey == row.id) return message.id;
    }
    // الصف مش موجود: يا إما كلمة المستخدم قالت إن المدخل مش حركة مالية، يا
    // إما القاعدة رفضت الكتابة. الاتنين لازم يبانوا، مش يعدّوا في صمت.
    throw StateError('المدخل ما اتسجلش في قايمة المراجعة');
  }

  @override
  Future<int> saveConfirmed({
    required int reviewId,
    required IngestDraft draft,
    int? accountId,
  }) {
    final double? amount = draft.amount;
    final String title = (draft.title ?? '').trim();
    if (amount == null || amount <= 0) {
      throw StateError('المدخل مالوش مبلغ');
    }
    if (title.isEmpty) {
      throw StateError('المدخل مالوش اسم');
    }
    return _database.createTransactionFromReviewMessage(
      reviewId: reviewId,
      title: title,
      type: draft.type,
      amount: amount,
      category: draft.categoryId ?? 'other',
      date: draft.date ?? DateTime.now(),
      accountId: accountId,
    );
  }

  @override
  Future<int> pendingCount() => _database.pendingReviewCount();

  @override
  Future<List<Map<String, dynamic>>> accounts() => _database.getAccounts();
}
