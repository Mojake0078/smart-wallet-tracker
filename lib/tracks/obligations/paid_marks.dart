// البند ٢٧: تعليم أي التزام مدفوعًا بلمسة واحدة.
//
// الالتزام عندنا نوعين: قسط في `instalment_plans` واشتراك في `subscriptions`،
// والاتنين بيعرضهم `commitments.dart` في قايمة واحدة. اللي كان ناقص إن
// «مدفوع» كان بيتعلم على الأقساط بس (عدّاد `paid_count`)، فالفاتورة والاشتراك
// كانوا بيفضلوا في القايمة بعد ما يتدفعوا.
//
// القرارات اللي هنا:
//   • التعليم علامة لوحدها في جدولنا (`ora_obligation_marks`)، مش كتابة في
//     جدول الاشتراكات ولا في جدول الأقساط. السبب: الالتزام بيتكرر، والعلامة
//     بتخص دورة واحدة (شهر)، فمفتاحها (النوع + رقم الالتزام + الشهر).
//   • التعليم مابيسجلش مصروف. لو سجّل، والرسالة البنكية وصلت بعد كده، يبقى
//     المصروف اتخصم مرتين — وده اللي البند بيقول عليه «من غير خصم مزدوج».
//   • لمسة تانية على نفس الالتزام في نفس الشهر مابتضيفش علامة تانية ولا
//     بتغيّر أي مجموع: بترجع `alreadyPaid` والشاشة بتقول كده.
//   • الشهر اللي فات واتعلم مدفوع بيفضل مدفوع، والشهر الجاي بيبدأ نضيف.
import 'package:flutter/foundation.dart';

import '../../commitments.dart';
import '../../instalments.dart';

/// نوع الالتزام. القسط والاشتراك عمرهم ما بيتطابقوا: كل واحد في جدوله.
enum ObligationKind { instalment, subscription }

extension ObligationKindText on ObligationKind {
  /// الاسم الداخلي اللي بيتكتب في الداتابيز بس. مش بيظهر على شاشة.
  String get id =>
      this == ObligationKind.instalment ? 'instalment' : 'subscription';

  /// الاسم اللي المستخدم بيشوفه.
  String get arabicLabel =>
      this == ObligationKind.instalment ? 'قسط' : 'اشتراك';

  static ObligationKind? fromId(String? value) {
    switch (value) {
      case 'instalment':
        return ObligationKind.instalment;
      case 'subscription':
        return ObligationKind.subscription;
    }
    return null;
  }
}

/// مفتاح الدورة: سنة وشهر. الالتزام الشهري بيتعلم مرة في الشهر.
String periodKeyFor(DateTime date) =>
    '${date.year}-${date.month.toString().padLeft(2, '0')}';

/// علامة «مدفوع» على دورة واحدة من التزام واحد.
@immutable
class PaidMark {
  const PaidMark({
    required this.kind,
    required this.sourceId,
    required this.periodKey,
    required this.amount,
    required this.paidAt,
  });

  final ObligationKind kind;
  final int sourceId;
  final String periodKey;

  /// المبلغ وقت التعليم — بنحفظه عشان الصف يفضل مفهوم لو مبلغ الالتزام اتغيّر
  /// بعد كده.
  final double amount;
  final DateTime paidAt;

  bool sameAs(ObligationKind kind, int sourceId, String periodKey) =>
      this.kind == kind &&
      this.sourceId == sourceId &&
      this.periodKey == periodKey;

  Map<String, Object?> toRow() => <String, Object?>{
    'kind': kind.id,
    'source_id': sourceId,
    'period_key': periodKey,
    'amount': amount,
    'paid_at': paidAt.toIso8601String(),
  };

  static PaidMark? fromRow(Map<String, Object?> row) {
    final ObligationKind? kind = ObligationKindText.fromId(
      row['kind']?.toString(),
    );
    final Object? id = row['source_id'];
    final String? period = row['period_key']?.toString();
    if (kind == null || id is! num || period == null || period.isEmpty) {
      return null;
    }
    final DateTime? at = DateTime.tryParse('${row['paid_at'] ?? ''}');
    if (at == null) return null;
    return PaidMark(
      kind: kind,
      sourceId: id.toInt(),
      periodKey: period,
      amount: (row['amount'] as num?)?.toDouble() ?? 0,
      paidAt: at,
    );
  }
}

/// فيه علامة للدورة دي؟
bool isMarkedPaid({
  required List<PaidMark> marks,
  required ObligationKind kind,
  required int sourceId,
  required String periodKey,
}) => marks.any((PaidMark mark) => mark.sameAs(kind, sourceId, periodKey));

/// نتيجة اللمسة.
enum MarkPaidOutcome {
  /// اتكتبت علامة جديدة.
  recorded,

  /// الدورة دي كانت متعلّمة خلاص. مفيش علامة تانية ومفيش مجموع اتغيّر.
  alreadyPaid,
}

@immutable
class MarkPaidResult {
  const MarkPaidResult({required this.marks, required this.outcome});

  /// القايمة اللي الشاشة بتعرضها بعد اللمسة.
  final List<PaidMark> marks;
  final MarkPaidOutcome outcome;

  bool get changed => outcome == MarkPaidOutcome.recorded;
}

/// اللمسة نفسها: دالة نضيفة عشان الشاشة ماتقررش حاجة بنفسها.
MarkPaidResult markPaid({
  required List<PaidMark> marks,
  required ObligationKind kind,
  required int sourceId,
  required String periodKey,
  required double amount,
  required DateTime now,
}) {
  if (isMarkedPaid(
    marks: marks,
    kind: kind,
    sourceId: sourceId,
    periodKey: periodKey,
  )) {
    return MarkPaidResult(marks: marks, outcome: MarkPaidOutcome.alreadyPaid);
  }
  return MarkPaidResult(
    marks: <PaidMark>[
      ...marks,
      PaidMark(
        kind: kind,
        sourceId: sourceId,
        periodKey: periodKey,
        amount: amount,
        paidAt: now,
      ),
    ],
    outcome: MarkPaidOutcome.recorded,
  );
}

/// صف في شاشة «علّم مدفوع»: التزام بدورته.
@immutable
class BillRow {
  const BillRow({
    required this.kind,
    required this.sourceId,
    required this.name,
    required this.mark,
    required this.amount,
    required this.dueDate,
    required this.paid,
    this.paidAt,
  });

  final ObligationKind kind;
  final int sourceId;

  /// العنوان اللي المستخدم بيشوفه، وفيه رقم القسط لو كان قسط.
  final String name;

  /// حروف العلامة في البلاطة.
  final String mark;
  final double amount;
  final DateTime dueDate;
  final bool paid;
  final DateTime? paidAt;

  String get periodKey => periodKeyFor(dueDate);

  bool get isInstalment => kind == ObligationKind.instalment;

  /// كام يوم فاضل (سالب يعني متأخر).
  int daysLeft(DateTime now) =>
      dayStart(dueDate).difference(dayStart(now)).inDays;

  /// فات معاده ولسه ما اتعلمش مدفوع.
  bool isLate(DateTime now) => !paid && daysLeft(now) < 0;

  /// مستحق النهاردة.
  bool isToday(DateTime now) => daysLeft(now) == 0;
}

/// الالتزامات اللي في المدى، وكل واحد واخد حالته من العلامات.
///
/// المصدر هو `commitments.dart` نفسه: لو القايمة اللي في شاشة الالتزامات
/// اتغيّرت، الشاشة دي بتتغيّر معاها، مفيش حساب تاني بيتفرّع.
List<BillRow> billRows({
  required List<InstalmentPlan> plans,
  required List<Map<String, dynamic>> subscriptions,
  required List<PaidMark> marks,
  required DateTime now,
  int horizonDays = kCommitmentHorizonDays,
}) {
  final DateTime from = dayStart(now);
  final List<Commitment> items = upcomingCommitments(
    plans: plans,
    subscriptions: subscriptions,
    from: from,
    to: from.add(Duration(days: horizonDays)),
  );
  final List<BillRow> rows = <BillRow>[];
  for (final Commitment item in items) {
    final ObligationKind kind = item.isInstalment
        ? ObligationKind.instalment
        : ObligationKind.subscription;
    final String key = periodKeyFor(item.dueDate);
    final bool paid = isMarkedPaid(
      marks: marks,
      kind: kind,
      sourceId: item.sourceId,
      periodKey: key,
    );
    DateTime? paidAt;
    if (paid) {
      for (final PaidMark mark in marks) {
        if (mark.sameAs(kind, item.sourceId, key)) {
          paidAt = mark.paidAt;
          break;
        }
      }
    }
    final String name = item.isInstalment && item.instalmentIndex != null
        ? '${item.name} — القسط ${item.instalmentIndex} من ${item.instalmentsTotal}'
        : item.name;
    rows.add(
      BillRow(
        kind: kind,
        sourceId: item.sourceId,
        name: name,
        mark: item.mark,
        amount: item.amount,
        dueDate: item.dueDate,
        paid: paid,
        paidAt: paidAt,
      ),
    );
  }
  return rows;
}

/// إجماليات الشاشة. المدفوع والمتبقي بيتحسبوا من نفس الصفوف، فمجموعهم دايمًا
/// بيساوي إجمالي اللي في المدى.
@immutable
class BillSummary {
  const BillSummary({
    required this.count,
    required this.paidCount,
    required this.total,
    required this.paidTotal,
    required this.lateCount,
  });

  final int count;
  final int paidCount;
  final double total;
  final double paidTotal;
  final int lateCount;

  double get remaining => (total - paidTotal).clamp(0, double.infinity);
}

BillSummary billSummary(List<BillRow> rows, DateTime now) {
  double total = 0;
  double paid = 0;
  int paidCount = 0;
  int late = 0;
  for (final BillRow row in rows) {
    total += row.amount;
    if (row.paid) {
      paid += row.amount;
      paidCount++;
    } else if (row.isLate(now)) {
      late++;
    }
  }
  return BillSummary(
    count: rows.length,
    paidCount: paidCount,
    total: total,
    paidTotal: paid,
    lateCount: late,
  );
}

/// الحركة اللي في السجل بنفس مبلغ الالتزام في نفس الشهر.
///
/// ده مش ربط ولا خصم: الشاشة بتقول للمستخدم «المصروف ده مسجّل عندك خلاص»
/// عشان ما يستغربش ليه تعليم مدفوع مابيغيّرش صافي المصاريف. المطابقة بالمبلغ
/// والشهر بس، ولو فيه أكتر من حركة بنفس المبلغ بنقول «فيه» مش «دي».
bool expenseAlreadyRecorded({
  required BillRow bill,
  required List<Map<String, dynamic>> transactions,
}) {
  final String key = bill.periodKey;
  for (final Map<String, dynamic> tx in transactions) {
    if ('${tx['type'] ?? ''}' != 'debit') continue;
    final double amount = (tx['amount'] as num?)?.toDouble() ?? 0;
    if ((amount - bill.amount).abs() > 0.005) continue;
    final DateTime? at = DateTime.tryParse(
      '${tx['received_at'] ?? tx['created_at'] ?? ''}',
    );
    if (at == null) continue;
    if (periodKeyFor(at) != key) continue;
    return true;
  }
  return false;
}
