/// اللقطة اللي شاشات «الفهم والتحليل» بتقرا منها.
///
/// الأربع شاشات في المسار ده (أعلى من المعتاد، تحليلات الفترة، قفل اليوم،
/// رسايل من مصدر مجهول) كلها بتشتغل على نفس اللقطة: نفس العمليات ونفس
/// الحسابات في نفس اللحظة. الشاشة بتاخد اللقطة من برّه، فالحساب كله هنا دالة
/// نقيّة بتتاخد على قايمة صفوف، والاختبار بيحطّ صفوفه بنفسه من غير قاعدة بيانات.
///
/// وكل رقم في الشاشات دي بيتحسب من صفوف موجودة في اللقطة. مفيش رقم بيتولّد من
/// فراغ، ومفيش متوسط بيتحسب على بيانات مش موجودة: لما التاريخ ما يكفيش،
/// الشاشة بتقول السبب بدل ما تطبع رقم.
library;

import 'package:flutter/foundation.dart';

import '../../account_types.dart';
import '../../analytics_range.dart';
import '../budgets/budget_rules.dart';
import '../../digits.dart';
import '../../merchant_alias.dart';
import '../../review_queue.dart';
import '../../spending.dart';

/// حساب واحد زي ما الشاشات محتاجاه: الرصيد والنوع والذيل.
@immutable
class InsightAccount {
  const InsightAccount({
    required this.id,
    required this.bankName,
    required this.last4,
    required this.balance,
    required this.accountType,
    this.closedAt,
  });

  final int id;
  final String bankName;

  /// آخر أربع خانات زي ما المستخدم كتبهم (ممكن يكون فيهم حرف مقنّع).
  final String last4;
  final double balance;
  final String accountType;

  /// المقفول رصيده اتنقل لحساب جديد، فمايتحسبش مرتين.
  final DateTime? closedAt;

  bool get isOpen => closedAt == null;

  bool get isCreditCardAccount => isCreditCard(accountType);

  static InsightAccount fromRow(Map<String, dynamic> row) => InsightAccount(
    id: (row['id'] as num?)?.toInt() ?? 0,
    bankName: (row['bank_name'] ?? '').toString(),
    last4: (row['last4'] ?? '').toString(),
    balance: (row['balance'] as num?)?.toDouble() ?? 0,
    accountType: (row['account_type'] ?? '').toString(),
    closedAt: DateTime.tryParse((row['closed_at'] ?? '').toString()),
  );
}

/// كل اللي الشاشات محتاجاه في لحظة واحدة.
@immutable
class InsightSnapshot {
  const InsightSnapshot({
    required this.now,
    required this.transactions,
    this.accounts = const <InsightAccount>[],
    this.budgets = const <BudgetLimit>[],
    this.monthlyCommitments = 0,
    this.subscriptionCount = 0,
    this.instalmentPlanCount = 0,
    this.pendingMessages = const <ReviewMessage>[],
  });

  /// الساعة اللي كل حساب بيتحسب عليها. بتتاخد من برّه عشان الاختبار يثبّتها.
  final DateTime now;

  /// صفوف جدول العمليات زي ما هي (نفس أعمدة `transactions`).
  final List<Map<String, dynamic>> transactions;

  final List<InsightAccount> accounts;

  /// الميزانيات الشهرية المحددة، لو المستخدم حاطط أي واحدة.
  final List<BudgetLimit> budgets;

  /// الالتزام الشهري الثابت: أقساط + اشتراكات مفعّلة.
  final double monthlyCommitments;

  final int subscriptionCount;
  final int instalmentPlanCount;

  /// الرسايل اللي مستنية تأكيد المستخدم.
  final List<ReviewMessage> pendingMessages;

  List<InsightAccount> get openAccounts =>
      accounts.where((InsightAccount a) => a.isOpen).toList();

  /// الفلوس المتاحة: أرصدة الحسابات المفتوحة من غير كروت الائتمان، لأن حد
  /// الكارت مش فلوس موجودة. نفس قاعدة `calculateCashBalance` في الرئيسية.
  double get availableBalance => openAccounts
      .where((InsightAccount a) => !a.isCreditCardAccount)
      .fold<double>(0, (double sum, InsightAccount a) => sum + a.balance);
}

/// أول لحظة في اليوم. كل حساب الأيام هنا بيمشي على اليوم مش على الساعة.
DateTime insightDayStart(DateTime when) =>
    DateTime(when.year, when.month, when.day);

/// يوم مقفول ولا لأ بيتقارن بالتاريخ ده، مش بوقت التسجيل.
String insightDayKey(DateTime when) {
  final DateTime day = insightDayStart(when);
  String two(int v) => v.toString().padLeft(2, '0');
  return '${day.year}-${two(day.month)}-${two(day.day)}';
}

/// تاريخ بيتعرض في الشاشة: 17/12/2026 بأرقام لاتينية.
String insightDateAr(DateTime when) {
  String two(int v) => v.toString().padLeft(2, '0');
  return '${two(when.day)}/${two(when.month)}/${when.year}';
}

/// وقت بيتعرض في الشاشة: 17/12 الساعة 21:05.
String insightDateTimeAr(DateTime when) {
  String two(int v) => v.toString().padLeft(2, '0');
  return '${two(when.day)}/${two(when.month)} الساعة ${two(when.hour)}:${two(when.minute)}';
}

/// وقت العملية. `received_at` وقت الرسالة نفسها و`created_at` وقت التسجيل؛
/// بنقدّم وقت الرسالة عشان رسالة اتستوردت متأخر تفضل في يومها.
DateTime? insightWhen(Map<String, dynamic> tx) {
  final Object? raw = tx['received_at'] ?? tx['created_at'];
  if (raw == null) return null;
  return DateTime.tryParse(raw.toString());
}

double insightAmount(Map<String, dynamic> tx) =>
    (tx['amount'] as num?)?.toDouble() ?? 0;

int insightRowId(Map<String, dynamic> tx) => (tx['id'] as num?)?.toInt() ?? 0;

/// اسم التاجر الموحّد: «كارفور مصر» و«CARREFOUR» صف واحد في التحليلات.
String insightMerchant(Map<String, dynamic> tx) =>
    merchantKey((tx['title'] ?? '').toString());

/// الوسيط (المتوسط اللي في النص).
///
/// المتوسط الحسابي بيتحرّك مع صف واحد كبير، و«اليوم المعتاد» المفروض ما
/// يتحركش عشان فاتورة واحدة. الوسيط بيسيب الصفوف الشاذة على حالها.
double insightMedian(List<double> values) {
  if (values.isEmpty) return 0;
  final List<double> sorted = List<double>.of(values)..sort();
  final int middle = sorted.length ~/ 2;
  if (sorted.length.isOdd) return sorted[middle];
  return (sorted[middle - 1] + sorted[middle]) / 2;
}

/// المصادر اللي التطبيق بيعرفها: أرقام بعتت قبل كده، وبطاقات مربوطة بحسابات.
@immutable
class KnownSources {
  const KnownSources({
    this.senders = const <String>{},
    this.tails = const <String>{},
  });

  final Set<String> senders;
  final Set<String> tails;

  bool get isEmpty => senders.isEmpty && tails.isEmpty;
}

/// رقم المرسل بشكل واحد للمقارنة: أرقام لاتينية، من غير مسافات، بحروف كبيرة.
String insightSenderKey(String sender) =>
    normalizeDigits(sender)
        .replaceAll(RegExp(r'[\s\-()]+'), '')
        .toUpperCase()
        .trim();

/// ذيل البطاقة بشكل واحد للمقارنة.
String insightTailKey(String tail) =>
    normalizeDigits(tail).trim().toUpperCase();

/// المصادر المعروفة من البيانات نفسها: كل مرسل ظهر في عملية مسجّلة، وكل ذيل
/// مربوط بحساب أو ظهر في عملية قبل كده.
KnownSources knownSourcesFrom({
  required List<InsightAccount> accounts,
  required List<Map<String, dynamic>> transactions,
}) {
  final Set<String> senders = <String>{};
  final Set<String> tails = <String>{};
  for (final InsightAccount account in accounts) {
    final String key = insightTailKey(account.last4);
    if (key.isNotEmpty) tails.add(key);
  }
  for (final Map<String, dynamic> tx in transactions) {
    final String sender = insightSenderKey(
      (tx['source_sender'] ?? '').toString(),
    );
    if (sender.isNotEmpty) senders.add(sender);
    final String tail = insightTailKey((tx['account_tail'] ?? '').toString());
    if (tail.isNotEmpty) tails.add(tail);
  }
  return KnownSources(senders: senders, tails: tails);
}

/// صفوف المصروف في فترة، بنفس قواعد `spending.dart` (التحويل المحايد مش مصروف).
List<Map<String, dynamic>> insightSpendingRows(
  InsightSnapshot snapshot,
  DateRange range,
) => spendingTransactionsIn(snapshot.transactions, range);
