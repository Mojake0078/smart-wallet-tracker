/// «رسالة مش من مصدر معروف تبقى معلّقة» — البند 45.
///
/// قايمة المراجعة الحالية بتمسك الرسالة اللي المحلّل **ما قدرش يقراها**. اللي
/// ناقص كان حاجة تانية: رسالة المحلّل قادر يقراها، بس جاية من رقم أو بطاقة
/// التطبيق ما يعرفهاش. الرسالة دي بتتحوّل لعملية على طول، والمستخدم بيلاقي
/// عملية مش عارف جت منين — أو أسوأ، رسالة احتيال اتسجلت كأنها مصروف حقيقي.
///
/// القرار هنا دالة نقيّة: بتاخد المرسل، والذيل اللي في نص الرسالة، والمصادر
/// المعروفة، وبترجّع «تتسجل» أو «تتعلّق» مع سبب مكتوب. السبب هو اللي الشاشة
/// بتعرضه، عشان المستخدم يعرف يقرر: رقم جديد يضيفه، ولا رسالة ما تسجلش.
///
/// المصادر المعروفة مش قايمة مكتوبة في الكود: هي اللي عنده فعلاً — أرقام
/// بعتت قبل كده، وذيل أي حساب أو بطاقة مربوطة. رقم جديد بيتعرف من أول ما
/// المستخدم يأكد رسالة منه.
library;

import 'package:flutter/foundation.dart';

import '../../review_queue.dart';
import 'insight_snapshot.dart';

/// ليه الرسالة معلّقة.
enum InsightPendingReason {
  /// المرسل مش رقم معروف، ومفيش بطاقة في النص.
  unknownSender,

  /// المرسل معروف بس البطاقة اللي في النص مش مربوطة بحساب.
  unknownCard,

  /// الاتنين مش معروفين.
  unknownSenderAndCard,
}

extension InsightPendingReasonText on InsightPendingReason {
  /// السبب اللي المستخدم بيقراه.
  String get labelAr => switch (this) {
        InsightPendingReason.unknownSender =>
          'الرقم اللي بعت الرسالة مش معروف عندك',
        InsightPendingReason.unknownCard =>
          'المرسل معروف، بس البطاقة اللي في الرسالة مش مربوطة بأي حساب',
        InsightPendingReason.unknownSenderAndCard =>
          'الرقم مش معروف، والبطاقة كمان مش مربوطة بحساب',
      };
}

/// حكم واحد على مصدر رسالة.
@immutable
class InsightSourceVerdict {
  const InsightSourceVerdict({this.reason, this.tail, this.senderKey});

  /// null معناها إن المصدر معروف: تتسجل عادي.
  final InsightPendingReason? reason;

  /// الذيل اللي اتقرا من نص الرسالة، لو فيه.
  final String? tail;

  final String? senderKey;

  bool get isPending => reason != null;

  String get labelAr => reason?.labelAr ?? 'مصدر معروف';

  /// الرسالة اللي بتظهر جنب الرسالة المعلّقة، من غير كلام مرعب.
  static const String fraudNoteAr =
      'الرسالة دي مش من رقم أو بطاقة معروفة عندك، فسيبناها معلّقة لحد ما '
      'تأكدها. رسالة من مصدر مش معروف ممكن تكون محاولة احتيال.';
}

/// الحكم على مصدر رسالة واحدة.
///
/// الترتيب مقصود: البطاقة المعروفة بتحكم الأول، لأن الرسالة اللي بتتكلم عن
/// بطاقة عندك تبقى منك حتى لو الرقم اللي بعتها رقم خدمة جديد.
InsightSourceVerdict classifyIncomingSource({
  required String sender,
  String? tail,
  required KnownSources known,
}) {
  final String senderKey = insightSenderKey(sender);
  final String? tailKey =
      tail == null || tail.trim().isEmpty ? null : insightTailKey(tail);

  if (tailKey != null && known.tails.contains(tailKey)) {
    return InsightSourceVerdict(tail: tailKey, senderKey: senderKey);
  }

  final bool senderKnown = senderKey.isNotEmpty && known.senders.contains(senderKey);

  if (tailKey == null) {
    return InsightSourceVerdict(
      reason: senderKnown ? null : InsightPendingReason.unknownSender,
      senderKey: senderKey,
    );
  }

  return InsightSourceVerdict(
    reason: senderKnown
        ? InsightPendingReason.unknownCard
        : InsightPendingReason.unknownSenderAndCard,
    tail: tailKey,
    senderKey: senderKey,
  );
}

/// رسالة معلّقة واحدة، ومعاها سببها واللي النص بيقوله.
@immutable
class InsightPendingItem {
  const InsightPendingItem({
    required this.message,
    required this.verdict,
    required this.prefill,
  });

  final ReviewMessage message;
  final InsightSourceVerdict verdict;

  /// اللي النص بيقوله صريح: مبلغ وتاريخ وذيل. الخانة اللي النص ما قالهاش
  /// بتفضل null، والشاشة بتكتب «مش مذكور» بدل ما تخمّن.
  final ReviewPrefill prefill;

  DateTime? get receivedAt => message.receivedAt;

  double? get amount => prefill.amount;

  String get reasonAr => verdict.labelAr;
}

/// الرسايل المعلّقة اللي مصدرها مش معروف، الأحدث الأول.
///
/// الرسالة اللي مصدرها معروف ما بتظهرش هنا: دي شغلها قايمة المراجعة الأصلية
/// (الرسالة اللي المحلّل ما قدرش يقراها)، والشاشتين ما بيعرضوش نفس الرسالة
/// بسببين مختلفين.
List<InsightPendingItem> pendingFromUnknownSources(
  List<ReviewMessage> messages,
  KnownSources known,
) {
  final List<InsightPendingItem> items = <InsightPendingItem>[];
  for (final ReviewMessage message in messages) {
    if (message.status != ReviewStatus.pending) continue;
    final ReviewPrefill prefill = prefillFromReviewMessage(
      message.body,
      receivedAt: message.receivedAt,
    );
    final InsightSourceVerdict verdict = classifyIncomingSource(
      sender: message.sender,
      tail: prefill.last4,
      known: known,
    );
    if (!verdict.isPending) continue;
    items.add(InsightPendingItem(
      message: message,
      verdict: verdict,
      prefill: prefill,
    ));
  }
  items.sort((InsightPendingItem a, InsightPendingItem b) {
    final DateTime? wa = a.receivedAt;
    final DateTime? wb = b.receivedAt;
    if (wa != null && wb != null && wa != wb) return wb.compareTo(wa);
    return b.message.id.compareTo(a.message.id);
  });
  return items;
}
