// توصيل تنبيهات الميزانية بحياة التطبيق: بعد استيراد رسالة، ومرة عند الفتح.
//
// الحساب في [refreshBudgetAlerts]، والنداء من هنا. الفايدة إن التوصيل ده
// حاجة واحدة مكتوبة ومختبرة، مش سطرين متفرقين في شل التطبيق بيتنسوا.
//
// التنبيه بيتبعت مرة واحدة في الشهر لكل تصنيف ونوع (المفتاح في جدول
// budget_alert_log)، فنداء الفتح والاستيراد مع بعض مابيعملوش إشعارين.
//
// الإذن مابيتطلبش من هنا: طلبه في لحظة يقررها المستخدم (زرار التنبيهات في
// شاشة الميزانيات). لو الإذن مش موجود، الإشعار مابيوصلش والرقم بيفضل على
// الشاشة — من غير ما التطبيق يسأل عن إذن في وش المستخدم أول ما يفتح.
import 'budget_notifier.dart';
import 'budget_store.dart';
import 'budget_sync.dart';

/// بعد استيراد رسائل بنك: حد فئة عدّى أو قرب يعدّي بيتطلع تنبيه.
///
/// [notifier] بـ null معناها التنبيه الحقيقي؛ الاختبارات بتحط نسخة مزيفة.
Future<BudgetAlertResult> onBudgetsAfterImport({
  BudgetStore? store,
  DateTime? now,
  BudgetNotifier? notifier,
}) =>
    refreshBudgetAlerts(
      store: store ?? BudgetStore(),
      now: now,
      notifier: notifier ?? budgetNotifier,
    );

/// مرة عند فتح التطبيق: نفس الحساب، عشان حد عدّى من غير رسالة جديدة
/// (استيراد قديم، أو تعديل يدوي) يبان برضه.
Future<BudgetAlertResult> onBudgetsAtStart({
  BudgetStore? store,
  DateTime? now,
  BudgetNotifier? notifier,
}) =>
    refreshBudgetAlerts(
      store: store ?? BudgetStore(),
      now: now,
      notifier: notifier ?? budgetNotifier,
    );
