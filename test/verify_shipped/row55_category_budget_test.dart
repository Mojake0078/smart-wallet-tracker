// بند ٥٥ — ميزانية لكل تصنيف.
//
// اللي بيتأكد:
//  - الشاشة بتحسب مصروف التصنيف من صفوفه هو: food = 600 من 1000، فاضل 400،
//    ومصروف restaurants (900) مابيدخلش فيها.
//  - الصف اللي من غير تصنيف بيتقال عليه إنه مش داخل في أي ميزانية.
//  - تعديل الحد من الشاشة بيمشي على الحفظ الحقيقي (setCategoryBudget) ويظهر
//    في القاعدة.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/budgets.dart';
import 'package:smart_bank_tracker_egypt/budgets_page.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:smart_bank_tracker_egypt/piastres.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../db_isolation.dart';
import '../shot_helper.dart';

Future<void> _insert(
  app.DatabaseService db, {
  required String title,
  required double amount,
  required String category,
  int? accountId,
}) async {
  final Database raw = await db.database;
  // تاريخ نسبي: الشاشة بتحسب مصروف الشهر الحالي، فتاريخ مكتوب في شهر قديم
  // بيخلي الصف يختفي أول ما الشهر يتقلب.
  final String stamp = DateTime.now().toIso8601String();
  await raw.insert('transactions', <String, Object?>{
    'account_id': accountId,
    'title': title,
    'type': 'debit',
    // عمود amount في القاعدة بقى قروش صحاح (schema 20)، فبندخل قروش.
    'amount': piastresFromPounds(amount),
    'category': category,
    'raw_sms': 'رسالة تجريبية: $title',
    'source_sender': 'CIB',
    'received_at': stamp,
    'dedupe_key': 'verify-55-$title',
    'created_at': stamp,
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  final app.DatabaseService db = app.DatabaseService.instance;

  testWidgets('الميزانية بتحسب تصنيفها بس، وتعديل الحد بيتحفظ في القاعدة',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    late List<CategoryBudget> budgets;
    late List<Map<String, dynamic>> rows;
    await tester.runAsync(() async {
      await db.clearAllForTesting();
      await db.addAccount(
          bankName: 'CIB',
          accountType: 'debit_card',
          last4: '4456',
          initialBalance: 20000);
      final int accountId = (await db.getAccounts()).first['id'] as int;
      await db.setCategoryBudget('food', 1000);
      await _insert(db, title: 'سوبر ماركت', amount: 600, category: 'food', accountId: accountId);
      await _insert(db, title: 'مطعم', amount: 900, category: 'restaurants', accountId: accountId);
      await _insert(db, title: 'حاجة من غير تصنيف', amount: 500, category: '', accountId: accountId);
      budgets = await db.getCategoryBudgets();
      rows = await db.getTransactions();
    });

    expect(budgets.length, 1, reason: 'ميزانية واحدة محفوظة');
    expect(budgets.single.categoryId, 'food');

    await tester.pumpWidget(MaterialApp(
      theme: harnessTheme(Brightness.dark),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: BudgetsPage(
          budgets: budgets,
          transactions: rows,
          onSave: (String id, double limit) =>
              db.setCategoryBudget(id, limit),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    // صف الأكل: 600 من 1000.
    expect(find.byKey(const Key('budget-row-food')), findsOneWidget);
    final String foodAmount = tester
        .widget<Text>(find.byKey(const Key('budget-amount-food')))
        .data!;
    expect(foodAmount, contains('600'));
    expect(foodAmount, contains('1,000'));
    expect(find.textContaining('400'), findsOneWidget,
        reason: 'فاضل 400 من ميزانية الأكل');

    // المطاعم مش في أي ميزانية: مفيش صف ليها، ومصروفها مش محسوب في الأكل.
    expect(find.byKey(const Key('budget-row-restaurants')), findsNothing);
    expect(find.byKey(const Key('budget-uncategorized')), findsOneWidget,
        reason: 'صف من غير تصنيف لازم يتقال عليه');

    // تعديل الحد من الشاشة: 1000 → 1500.
    await tester.tap(find.byKey(const Key('budget-edit-food')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('budget-amount')), '1500');
    await tester.tap(find.byKey(const Key('budget-save')));
    await tester.pumpAndSettle();
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));

    final List<CategoryBudget> saved =
        (await tester.runAsync(() => db.getCategoryBudgets()))!;
    expect(saved.single.categoryId, 'food');
    expect(saved.single.monthlyLimit, closeTo(1500, 0.001),
        reason: 'الحد الجديد اتكتب في القاعدة من الشاشة');
  });
}
