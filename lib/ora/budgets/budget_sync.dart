// التحديثات اللي بتتنادى وقت فتح الشاشة (ووقت فتح التطبيق من مسار الدمج):
// تنبيهات الميزانية، وإيداعات الأهداف.
//
// الاتنين على نفس المبدأ: الحساب هنا، والكتابة في [BudgetStore]، والقرار
// (إرسال إشعار، مطابقة إيداع) بيتقال للمستخدم بالسبب.
import 'budget_notifier.dart';
import 'budget_rules.dart';
import 'budget_store.dart';

/// نتيجة تحديث التنبيهات.
class BudgetAlertResult {
  const BudgetAlertResult({
    required this.planned,
    required this.sent,
    required this.needsPermission,
    required this.enabled,
  });

  const BudgetAlertResult.disabled()
      : planned = const <BudgetAlert>[],
        sent = const <BudgetAlert>[],
        needsPermission = false,
        enabled = false;

  /// كل التنبيهات اللي الحساب طلعها، حتى اللي اتبعت قبل كده في الشهر.
  final List<BudgetAlert> planned;

  /// اللي اتبعت في النداء ده.
  final List<BudgetAlert> sent;

  /// محتاجين إذن إشعارات قبل ما نرسل.
  final bool needsPermission;

  /// التنبيهات شغالة من إعدادات التطبيق.
  final bool enabled;
}

/// بيحسب تنبيهات الميزانية، وبيبعت اللي لسه مابعتش في الشهر ده.
///
/// التنبيه الواحد بيتبعت مرة في الشهر لكل تصنيف ولكل نوع: لو المستخدم فتح
/// التطبيق عشر مرات وهو عند ٨٥٪ مش هيوصله عشر إشعارات.
///
/// [notifier] بـ null معناها حساب من غير إرسال (الاختبارات، والواجهة اللي
/// عايزة تعرض التنبيه جوه الشاشة).
Future<BudgetAlertResult> refreshBudgetAlerts({
  required BudgetStore store,
  DateTime? now,
  BudgetNotifier? notifier,
  bool askPermission = false,
}) async {
  final DateTime clock = now ?? DateTime.now();
  final ({double threshold, bool enabled}) settings = await store.alertSettings();
  if (!settings.enabled) return const BudgetAlertResult.disabled();
  final List<BudgetLimit> limits = await store.limits();
  if (limits.isEmpty) {
    return const BudgetAlertResult(
      planned: <BudgetAlert>[],
      sent: <BudgetAlert>[],
      needsPermission: false,
      enabled: true,
    );
  }
  final List<Map<String, dynamic>> transactions = await store.transactions();
  final List<BudgetRow> rows = limitedRows(
    budgetRows(limits, transactions, now: clock),
  );
  final List<BudgetAlert> planned = planBudgetAlerts(
    rows,
    now: clock,
    threshold: settings.threshold,
  );
  if (planned.isEmpty) {
    return const BudgetAlertResult(
      planned: <BudgetAlert>[],
      sent: <BudgetAlert>[],
      needsPermission: false,
      enabled: true,
    );
  }
  final Set<String> alreadySent = await store.sentAlertKeys(clock);
  final List<BudgetAlert> fresh = planned
      .where((BudgetAlert alert) => !alreadySent.contains(alert.key))
      .toList();
  if (fresh.isEmpty) {
    return BudgetAlertResult(
      planned: planned,
      sent: const <BudgetAlert>[],
      needsPermission: false,
      enabled: true,
    );
  }
  final BudgetNotifier? target = notifier;
  if (target == null) {
    return BudgetAlertResult(
      planned: planned,
      sent: const <BudgetAlert>[],
      needsPermission: false,
      enabled: true,
    );
  }
  if (askPermission && !await target.ensurePermission()) {
    return BudgetAlertResult(
      planned: planned,
      sent: const <BudgetAlert>[],
      needsPermission: true,
      enabled: true,
    );
  }
  final List<BudgetAlert> sent = <BudgetAlert>[];
  for (final BudgetAlert alert in fresh) {
    await target.show(
      id: budgetNotificationId(alert.key),
      title: budgetAlertTitle(alert),
      body: budgetAlertBody(alert, now: clock),
    );
    await store.markAlertSent(alert.key, clock);
    sent.add(alert);
  }
  return BudgetAlertResult(
    planned: planned,
    sent: sent,
    needsPermission: false,
    enabled: true,
  );
}

/// نتيجة تحديث إيداعات الأهداف.
class GoalSyncResult {
  const GoalSyncResult({
    required this.created,
    required this.matched,
    required this.goals,
    required this.deposits,
  });

  /// إيداعات مستحقة اتضافت.
  final int created;

  /// إيداعات اتعرف عليها من معاملات.
  final int matched;

  final List<SavingsGoal> goals;
  final List<GoalDeposit> deposits;
}

/// بيولّد الإيداعات المستحقة اللي لسه مش موجودة، ويطابق الموجود بمعاملات
/// المستخدم.
///
/// بيتنادى وقت فتح الشاشة: التطبيق مابيشتغلش في الخلفية، فالتحديث بيحصل
/// لما المستخدم يفتح. المطابقة نفسها مش محتاجة تطبيق شغال: بتبص على
/// المعاملات المسجلة وتاريخ الإيداع.
Future<GoalSyncResult> syncGoalDeposits({
  required BudgetStore store,
  DateTime? now,
  List<Map<String, dynamic>>? transactions,
}) async {
  final DateTime clock = now ?? DateTime.now();
  final List<SavingsGoal> goals = await store.goals();
  int created = 0;
  for (final SavingsGoal goal in goals) {
    if (goal.id == null) continue;
    for (final DateTime due in depositDueDates(goal, now: clock)) {
      await store.addDeposit(GoalDeposit(
        goalId: goal.id!,
        dueAt: due,
        amount: goal.monthlyDeposit,
      ));
    }
  }
  List<GoalDeposit> deposits = await store.deposits();
  final int before = deposits.length;
  created = before;
  final List<Map<String, dynamic>> rows =
      transactions ?? await store.transactions();
  for (final SavingsGoal goal in goals) {
    if (goal.id == null) continue;
    final List<GoalDeposit> mine = deposits
        .where((GoalDeposit deposit) => deposit.goalId == goal.id)
        .toList();
    final List<DepositMatch> matches = matchDeposits(
      deposits: mine,
      transactions: rows,
      now: clock,
    );
    for (final DepositMatch match in matches) {
      final GoalDeposit updated = match.deposit.copyWith(
        status: DepositStatus.matched,
        matchedTransactionId: match.transactionId,
        matchedAt: match.date,
        note: 'اتعرف عليها من ${match.reason}',
      );
      await store.updateDeposit(updated);
      deposits = <GoalDeposit>[
        for (final GoalDeposit deposit in deposits)
          if (deposit.id == updated.id) updated else deposit,
      ];
    }
  }
  return GoalSyncResult(
    created: created,
    matched: deposits
        .where((GoalDeposit deposit) => deposit.status == DepositStatus.matched)
        .length,
    goals: goals,
    deposits: deposits,
  );
}
