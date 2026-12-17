/// الوصلة بين شاشات «الفهم والتحليل» وبيانات التطبيق.
///
/// الملف ده هو المكان الوحيد في المسار اللي بيعرف `DatabaseService`. الشاشات
/// نفسها بتاخد دوال تحميل ومخزن، فالاختبارات بتحطّ بياناتها بنفسها من غير
/// قاعدة بيانات، والمسار ما بيلمسش `lib/main.dart` بأي تعديل: بيقرا منه بس.
library;

import 'package:flutter/foundation.dart';

import '../../budgets.dart';
import '../../commitments.dart';
import '../../instalments.dart';
import '../../main.dart' show DatabaseService;
import '../../review_queue.dart';
import 'insight_day_close.dart';
import 'insight_snapshot.dart';

/// مفتاح الأيام المقفولة في `app_meta`. جدول مفتاح/قيمة موجود من الأول،
/// فالقفل بيتحفظ من غير أي ترحيل على قاعدة البيانات.
const String kInsightDayCloseMetaKey = 'ora_insight_day_close_v1';

/// بيقرا اللقطة كلها مرة واحدة: الحسابات، والعمليات، والميزانيات، والالتزام،
/// والرسايل المعلّقة.
///
/// كل قراءة في `Future.wait` واحدة: خمس رحلات متتالية للقاعدة بيطوّلوا فتح
/// الشاشة من غير أي فايدة.
Future<InsightSnapshot> loadInsightSnapshot({DateTime? now}) async {
  final DatabaseService db = DatabaseService.instance;
  final List<Object?> results = await Future.wait<Object?>(<Future<Object?>>[
    db.getAccounts(),
    db.getTransactions(),
    db.getCategoryBudgets(),
    db.pendingReviewMessages(),
    db.getInstalmentPlans(),
  ]);

  final List<Map<String, dynamic>> accounts =
      (results[0] as List<Map<String, dynamic>>?) ?? <Map<String, dynamic>>[];
  final List<Map<String, dynamic>> transactions =
      (results[1] as List<Map<String, dynamic>>?) ?? <Map<String, dynamic>>[];
  final List<CategoryBudget> budgets =
      (results[2] as List<CategoryBudget>?) ?? const <CategoryBudget>[];
  final List<ReviewMessage> pending =
      (results[3] as List<ReviewMessage>?) ?? const <ReviewMessage>[];
  final List<InstalmentPlan> plans =
      (results[4] as List<InstalmentPlan>?) ?? const <InstalmentPlan>[];

  // الاشتراكات مش ليها دالة قراءة عامة؛ بنقراها من نفس القاعدة عشان الالتزام
  // الشهري يبقى كامل (أقساط + اشتراكات). فشل القراءة هنا ما يوقفش الشاشة:
  // الالتزام بيتحسب من الأقساط، والمحور بيقول إنه ناقص اشتراكات لو حصل.
  List<Map<String, dynamic>> subscriptions = const <Map<String, dynamic>>[];
  try {
    final raw = await db.database;
    subscriptions = <Map<String, dynamic>>[
      for (final Map<String, Object?> row in await raw.query('subscriptions'))
        Map<String, dynamic>.from(row),
    ];
  } catch (error) {
    debugPrint('INSIGHT_SUBSCRIPTIONS_READ_FAILED >>> $error');
  }

  return InsightSnapshot(
    now: now ?? DateTime.now(),
    transactions: transactions,
    accounts: <InsightAccount>[
      for (final Map<String, dynamic> row in accounts) InsightAccount.fromRow(row),
    ],
    budgets: budgets,
    monthlyCommitments: monthlyCommitments(
      plans: plans,
      subscriptions: subscriptions,
    ),
    subscriptionCount: subscriptions.length,
    instalmentPlanCount: plans.length,
    pendingMessages: pending,
  );
}

/// مخزن الأيام المقفولة على `app_meta`.
DayCloseStore insightDayCloseStore() => CallbackDayCloseStore(
      read: () => DatabaseService.instance.readMeta(kInsightDayCloseMetaKey),
      write: (String value) =>
          DatabaseService.instance.writeMeta(kInsightDayCloseMetaKey, value),
    );
