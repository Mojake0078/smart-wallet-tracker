// مصدر بيانات المساعد: قراءة واحدة من قاعدة التطبيق نفسها.
//
// المساعد مابيقراش من أي مكان تاني: نفس `DatabaseService` اللي التحليلات
// والميزانيات والالتزامات بتقرا منه، ونفس الصفوف اللي على الشاشات. فمفيش رقم
// في المساعد مش موجود في التطبيق، ومفيش طلب شبكة واحد في الملف ده.
import '../budgets/budget_rules.dart';
import '../../instalments.dart';
import '../../main.dart' show DatabaseService;
import 'assistant_engine.dart';

/// لقطة البيانات اللي المساعد بيحسب منها.
Future<AssistantData> loadAssistantData({DateTime? now}) async {
  final DatabaseService service = DatabaseService.instance;
  final List<Map<String, dynamic>> transactions = await service
      .getTransactions();
  final List<BudgetLimit> budgets = await service.getCategoryBudgets();
  final List<InstalmentPlan> plans = await service.getInstalmentPlans();
  final List<Map<String, dynamic>> subscriptions = await service
      .savedSubscriptions();
  return AssistantData(
    transactions: transactions,
    budgets: budgets,
    plans: plans,
    subscriptions: subscriptions,
    now: now ?? DateTime.now(),
  );
}
