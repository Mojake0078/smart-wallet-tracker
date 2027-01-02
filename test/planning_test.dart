// الميزانيات والاشتراكات: الشاشات بتشتغل على البيانات الصح، والحفظ بيروح
// لقاعدة البيانات ويرجع.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/budgets.dart';
import 'package:smart_bank_tracker_egypt/budgets_page.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:smart_bank_tracker_egypt/subscriptions.dart';
import 'package:smart_bank_tracker_egypt/subscriptions_page.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_isolation.dart';

Map<String, dynamic> tx(String category, double amount, {String title = 'متجر'}) =>
    <String, dynamic>{
      'title': title,
      'type': 'debit',
      'amount': amount,
      'category': category,
      // نسبي: صفحة الميزانيات بتحسب الشهر الحالي، فتاريخ ثابت في شهر قديم
      // بيخلي المصروف صفر أول ما الشهر يتقلب.
      'received_at': DateTime.now().toIso8601String(),
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  test('الميزانية بتتحفظ وبتتشال بحد صفر', () async {
    final app.DatabaseService db = app.DatabaseService.instance;
    await db.clearAllForTesting();
    await db.setCategoryBudget('food', 1500);
    await db.setCategoryBudget('restaurants', 800);
    expect((await db.getCategoryBudgets()).length, 2);

    await db.setCategoryBudget('food', 2000);
    final List<CategoryBudget> budgets = await db.getCategoryBudgets();
    expect(budgets.firstWhere((b) => b.categoryId == 'food').monthlyLimit, 2000);

    await db.setCategoryBudget('food', 0);
    expect((await db.getCategoryBudgets()).length, 1);
  });

  test('الاشتراك بيتثبت وبيترفض، والرفض بيفضل', () async {
    final app.DatabaseService db = app.DatabaseService.instance;
    await db.clearAllForTesting();
    final SubscriptionSuggestion suggestion = SubscriptionSuggestion(
      merchantKey: 'NETFLIX',
      label: 'NETFLIX',
      amount: 165,
      occurrences: 3,
      lastChargedAt: DateTime(2026, 12, 4),
      nextExpectedAt: DateTime(2027, 1, 3),
    );
    await db.saveSubscription(suggestion);
    final List<Map<String, dynamic>> saved = await db.savedSubscriptions();
    expect(saved.length, 1);
    expect(saved.single['merchant_key'], 'NETFLIX');
    expect(saved.single['cadence_days'], 30);

    await db.dismissSubscription('SPOTIFY');
    expect(await db.dismissedSubscriptions(), contains('SPOTIFY'));
    // الرفض مابيشيلش اشتراك مثبت.
    expect((await db.savedSubscriptions()).length, 1);
  });

  testWidgets('صفحة الميزانيات: إضافة ميزانية من المنتقي', (WidgetTester tester) async {
    final List<MapEntry<String, double>> saved = <MapEntry<String, double>>[];
    await tester.pumpWidget(MaterialApp(
      home: BudgetsPage(
        budgets: const <CategoryBudget>[],
        transactions: <Map<String, dynamic>>[
          tx('food', 300),
          tx('restaurants', 900),
        ],
        onSave: (String id, double limit) async {
          saved.add(MapEntry<String, double>(id, limit));
        },
      ),
    ));
    expect(find.byKey(const Key('budget-empty')), findsOneWidget);

    await tester.tap(find.byKey(const Key('budget-add')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('budget-category-picker')), findsOneWidget);
    await tester.tap(find.byKey(const Key('budget-pick-food')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('budget-amount')), '1000');
    await tester.tap(find.byKey(const Key('budget-save')));
    await tester.pumpAndSettle();

    expect(saved.single.key, 'food');
    expect(saved.single.value, 1000);
    expect(find.byKey(const Key('budget-row-food')), findsOneWidget);
    // 300 من الأكل، والمطاعم مش داخلة.
    expect(find.textContaining('300.00 / 1,000.00'), findsOneWidget);
  });

  testWidgets('صفحة الميزانيات: اللي عدّى الحد بيبان', (WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(
      home: BudgetsPage(
        budgets: const <CategoryBudget>[
          CategoryBudget(categoryId: 'food', monthlyLimit: 200),
        ],
        transactions: <Map<String, dynamic>>[tx('food', 300)],
        onSave: (String id, double limit) async {},
      ),
    ));
    expect(find.textContaining('عدّيت الحد'), findsOneWidget);
    expect(find.byKey(const Key('budget-uncategorized')), findsNothing);
  });

  testWidgets('صفحة الاشتراكات: تثبيت ورفض', (WidgetTester tester) async {
    final List<String> confirmed = <String>[];
    final List<String> dismissed = <String>[];
    await tester.pumpWidget(MaterialApp(
      home: SubscriptionsPage(
        suggestions: <SubscriptionSuggestion>[
          SubscriptionSuggestion(
            merchantKey: 'NETFLIX',
            label: 'NETFLIX',
            amount: 165,
            occurrences: 3,
            lastChargedAt: DateTime(2026, 12, 4),
            nextExpectedAt: DateTime(2027, 1, 3),
          ),
        ],
        saved: const <Map<String, dynamic>>[],
        onConfirm: (SubscriptionSuggestion s) async => confirmed.add(s.merchantKey),
        onDismiss: (String key) async => dismissed.add(key),
        onRemoveSaved: (int id) async {},
      ),
    ));
    expect(find.byKey(const Key('subs-suggest-NETFLIX')), findsOneWidget);
    expect(find.byKey(const Key('subs-rule')), findsOneWidget);

    await tester.tap(find.byKey(const Key('subs-confirm-NETFLIX')));
    await tester.pumpAndSettle();
    expect(confirmed, <String>['NETFLIX']);
    expect(find.byKey(const Key('subs-suggest-NETFLIX')), findsNothing);
  });

  testWidgets('صفحة الاشتراكات: «مش اشتراك» بيشيل الاقتراح',
      (WidgetTester tester) async {
    final List<String> dismissed = <String>[];
    await tester.pumpWidget(MaterialApp(
      home: SubscriptionsPage(
        suggestions: <SubscriptionSuggestion>[
          SubscriptionSuggestion(
            merchantKey: 'SPOTIFY',
            label: 'SPOTIFY',
            amount: 79,
            occurrences: 3,
            lastChargedAt: DateTime(2026, 12, 4),
            nextExpectedAt: DateTime(2027, 1, 3),
          ),
        ],
        saved: const <Map<String, dynamic>>[],
        onConfirm: (SubscriptionSuggestion s) async {},
        onDismiss: (String key) async => dismissed.add(key),
        onRemoveSaved: (int id) async {},
      ),
    ));
    await tester.tap(find.byKey(const Key('subs-dismiss-SPOTIFY')));
    await tester.pumpAndSettle();
    expect(dismissed, <String>['SPOTIFY']);
    expect(find.byKey(const Key('subs-none-suggested')), findsOneWidget);
  });
}
