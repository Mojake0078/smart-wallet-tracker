// البند ٣٢: تقسيم فاتورة برابط وتتبع مين دفع.
//
// التطبيق مابيتصلش بالإنترنت أصلاً (مفيش صلاحية إنترنت، ومفيش سيرفر)، فمفيش
// «رابط» على ويب. اللي بنقدر نعمله بأمانة:
//   • تقسيم الفاتورة على أشخاص، بمبالغ بتجمع بالظبط على إجمالي الفاتورة.
//   • تتبع مين دفع ومين لسه.
//   • رسالة جاهزة فيها الإجمالي ونصيب كل واحد ومرجع، بتتبعت من شيت المشاركة
//     في النظام — وده قرار المستخدم هو، مش التطبيق.
//
// قاعدة مش بتتكسر: مفيش أي حاجة بتتبعت لوحدها. الرسالة بتتجهّز، وبتتعرض على
// المستخدم بنصها بالظبط، ومابتتبعتش غير لما يوافق على النص ده بالظبط ويدوس
// زرار الشير. لو النص أو المستلم اتغيّر بعد الموافقة، الموافقة بتقع والنص
// الجديد محتاج موافقة تانية (`ShareGate`).
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../instalments.dart' show shortArabicDate;
import '../../money_format.dart';

/// نصيب شخص واحد في الفاتورة.
@immutable
class SplitShare {
  const SplitShare({
    required this.person,
    required this.amount,
    this.paid = false,
    this.paidAt,
  });

  final String person;
  final double amount;
  final bool paid;
  final DateTime? paidAt;

  SplitShare copyWith({bool? paid, DateTime? paidAt}) => SplitShare(
        person: person,
        amount: amount,
        paid: paid ?? this.paid,
        paidAt: paidAt ?? this.paidAt,
      );
}

/// فاتورة مقسومة.
@immutable
class BillSplit {
  const BillSplit({
    required this.id,
    required this.title,
    required this.total,
    required this.payer,
    required this.reference,
    required this.createdAt,
    required this.shares,
    this.sharedAt,
    this.sharedWith,
  });

  final int id;
  final String title;
  final double total;

  /// اللي دفع الفاتورة (المستخدم عادةً).
  final String payer;

  /// المرجع اللي بيتكتب في الرسالة عشان الطرف التاني يعرف هي أنهي فاتورة.
  final String reference;
  final DateTime createdAt;
  final List<SplitShare> shares;

  /// آخر مرة اتبعتت رسالة فيها. null معناها لسه ما اتبعتتش.
  final DateTime? sharedAt;
  final String? sharedWith;

  double get sharesTotal =>
      shares.fold<double>(0, (double sum, SplitShare s) => sum + s.amount);

  BillSplit copyWith({
    String? title,
    String? payer,
    List<SplitShare>? shares,
    DateTime? sharedAt,
    String? sharedWith,
  }) =>
      BillSplit(
        id: id,
        title: title ?? this.title,
        total: total,
        payer: payer ?? this.payer,
        reference: reference,
        createdAt: createdAt,
        shares: shares ?? this.shares,
        sharedAt: sharedAt ?? this.sharedAt,
        sharedWith: sharedWith ?? this.sharedWith,
      );
}

/// قسمة الفاتورة على [people] نصيب، بالقرش وبدون كسر ضايع.
///
/// الفرق اللي بيفضل من القسمة بيتوزّع قرش على أول الأنصبة، فمجموع الأنصبة
/// بيساوي إجمالي الفاتورة بالظبط. `450 / 3` = 150 لكل واحد، و`100 / 3` =
/// 33.34 و33.33 و33.33.
List<double> splitAmounts(double total, int people) {
  if (people <= 0 || total <= 0) return const <double>[];
  final int cents = (total * 100).round();
  final int base = cents ~/ people;
  final int remainder = cents - base * people;
  return <double>[
    for (int i = 0; i < people; i++) (base + (i < remainder ? 1 : 0)) / 100,
  ];
}

/// إجماليات التتبع: اللي اتلمّ واللي لسه.
@immutable
class SplitTotals {
  const SplitTotals({
    required this.total,
    required this.collected,
    required this.outstanding,
    required this.paidCount,
    required this.peopleCount,
  });

  final double total;
  final double collected;
  final double outstanding;
  final int paidCount;
  final int peopleCount;
}

SplitTotals splitTotals(BillSplit split) {
  double collected = 0;
  int paid = 0;
  for (final SplitShare share in split.shares) {
    if (share.paid) {
      collected += share.amount;
      paid++;
    }
  }
  final double total = split.sharesTotal;
  return SplitTotals(
    total: total,
    collected: collected,
    outstanding: math.max(0, total - collected).toDouble(),
    paidCount: paid,
    peopleCount: split.shares.length,
  );
}

/// مشاكل التقسيم قبل الحفظ. فاضية معناها سليم.
List<String> splitProblems(BillSplit split) {
  final List<String> problems = <String>[];
  if (split.title.trim().isEmpty) {
    problems.add('اكتب اسم الفاتورة.');
  }
  if (split.payer.trim().isEmpty) {
    problems.add('اكتب مين دفع الفاتورة.');
  }
  if (split.total <= 0) {
    problems.add('إجمالي الفاتورة لازم يكون أكبر من صفر.');
  }
  if (split.shares.isEmpty) {
    problems.add('زوّد شخص واحد على الأقل.');
  }
  final Set<String> seen = <String>{};
  for (final SplitShare share in split.shares) {
    if (share.person.trim().isEmpty) {
      problems.add('فيه شخص من غير اسم.');
      continue;
    }
    if (share.amount <= 0) {
      problems.add('نصيب «${share.person}» لازم يكون أكبر من صفر.');
    }
    if (!seen.add(share.person.trim())) {
      problems.add('«${share.person}» مكتوب مرتين.');
    }
  }
  if (problems.isEmpty && (split.sharesTotal - split.total).abs() > 0.005) {
    problems.add('مجموع الأنصبة مش مساوي لإجمالي الفاتورة.');
  }
  return problems;
}

/// رسالة جاهزة: النص اللي المستخدم بيوافق عليه بالظبط قبل أي شير.
@immutable
class PreparedShare {
  const PreparedShare({required this.recipient, required this.text});

  /// اللي الرسالة رايحة له. بيتكتب بمعرفة المستخدم.
  final String recipient;

  /// النص بالظبط زي ما هيتبعت.
  final String text;

  /// بصمة النص والمستلم. الموافقة بتتعلّق بالبصمة، فأي تغيير بيلغيها.
  String get fingerprint => '$recipient\u0000$text';
}

/// الرسالة اللي بتتبعت. عربي، وأرقام 123، وكل مبلغ من `formatMoney`.
String splitMessage(BillSplit split) {
  final StringBuffer out = StringBuffer();
  out.writeln('تقسيم فاتورة: ${split.title}');
  out.writeln('الإجمالي: ${formatMoney(split.total)}');
  out.writeln('دفعها: ${split.payer}');
  out.writeln('الأنصبة:');
  for (final SplitShare share in split.shares) {
    final String state = share.paid ? ' — دفع' : '';
    out.writeln('• ${share.person}: ${formatMoney(share.amount)}$state');
  }
  out.writeln('المرجع: ${split.reference}');
  out.write('اللي حوّل يقولّي، وأنا بعلّم في التطبيق.');
  return out.toString();
}

/// الرسالة لمستلم واحد، ومعاها المرجع.
PreparedShare prepareSplitShare(BillSplit split, String recipient) =>
    PreparedShare(recipient: recipient.trim(), text: splitMessage(split));

/// بوّابة الموافقة. الموافقة على نص معيّن، مش على الفكرة.
class ShareGate {
  String? _approved;

  void approve(PreparedShare share) => _approved = share.fingerprint;

  void revoke() => _approved = null;

  bool isApproved(PreparedShare share) => _approved == share.fingerprint;

  bool get hasApproval => _approved != null;
}

/// اللي بيبعت فعلًا. في التطبيق ده شيت المشاركة في النظام؛ في الاختبار نسخة
/// مزيفة بتسجّل اللي كان هيتشير.
abstract class ShareLauncher {
  Future<void> launch(PreparedShare share);
}

/// نتيجة محاولة الشير.
enum ShareOutcome {
  /// مفيش موافقة على النص ده بالظبط، فمفيش حاجة اتبعتت.
  needsApproval,

  /// اتفتح شيت المشاركة بالنص الموافق عليه.
  launched,

  /// النظام رفض يفتح شيت المشاركة.
  failed,
}

/// الشير نفسه. مابيتنادى غير من زرار المستخدم، وبعد الموافقة.
Future<ShareOutcome> sharePrepared({
  required ShareGate gate,
  required PreparedShare share,
  required ShareLauncher launcher,
}) async {
  if (share.recipient.trim().isEmpty || share.text.trim().isEmpty) {
    return ShareOutcome.needsApproval;
  }
  if (!gate.isApproved(share)) return ShareOutcome.needsApproval;
  try {
    await launcher.launch(share);
    return ShareOutcome.launched;
  } catch (error) {
    debugPrint('ORA_SHARE_FAILED >>> $error');
    return ShareOutcome.failed;
  }
}

/// «15 ديسمبر» — سطر التاريخ تحت اسم الفاتورة.
String splitDateLabel(DateTime date) => shortArabicDate(date);
