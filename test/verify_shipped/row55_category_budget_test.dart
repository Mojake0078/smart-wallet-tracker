// بند ٥٥ — ميزانية لكل تصنيف.
//
// الشاشة القديمة (lib/budgets_page.dart) اتشالت، والبند ده بقى بيتأكد على
// الشاشة الوحيدة اللي فاضلة (tracks/budgets/budget_home_page.dart) وبنفس
// قاعدة البيانات (جدول category_budgets).
//
// اللي بيتأكد:
//  - حد «أكل» بيغطي «أكل» وفروعه: 600 أكل + 900 مطاعم = 1,500 من 1,000،
//    عدّى بـ500، والمطاعم ليها سطر تحت الأكل.
//  - الصف اللي من غير تصنيف بيتقال عليه إنه مش داخل في أي ميزانية.
//  - تعديل الحد من الشاشة بيمشي على المخزن الحقيقي، والقيمة تظهر في
//    getCategoryBudgets (يعني نفس الجدول اللي التطبيق بيكتب ويقرا منه).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:smart_bank_tracker_egypt/money_format.dart';
import 'package:smart_bank_tracker_egypt/piastres.dart';
import 'package:smart_bank_tracker_egypt/tracks/budgets/budget_home_page.dart';
import 'package:smart_bank_tracker_egypt/tracks/budgets/budget_rules.dart';
import 'package:smart_bank_tracker_egypt/tracks/budgets/budget_store.dart';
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

/// وقت حقيقي شوية عشان شغل القاعدة يخلص (زي باقي هارنسات الريبو).
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 16; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 60)),
    );
    await tester.pump(const Duration(milliseconds: 60));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  final app.DatabaseService db = app.DatabaseService.instance;

  testWidgets('الميزانية بتحسب تصنيفها وفروعه، وتعديل الحد بيتحفظ في القاعدة', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 4000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.runAsync(() async {
      await db.clearAllForTesting();
      await db.addAccount(
        bankName: 'CIB',
        accountType: 'debit_card',
        last4: '4456',
        initialBalance: 20000,
      );
      final int accountId = (await db.getAccounts()).first['id'] as int;
      // الحد مكتوب من مسار التطبيق القديم (DatabaseService) عشان نتأكد إن
      // المخزن الجديد بيقرا نفس الجدول.
      await db.setCategoryBudget('food', 1000);
      await _insert(
        db,
        title: 'سوبر ماركت',
        amount: 600,
        category: 'food',
        accountId: accountId,
      );
      await _insert(
        db,
        title: 'مطعم',
        amount: 900,
        category: 'restaurants',
        accountId: accountId,
      );
      await _insert(
        db,
        title: 'حاجة من غير تصنيف',
        amount: 500,
        category: '',
        accountId: accountId,
      );
    });

    final List<BudgetLimit> budgets = (await tester.runAsync(
      () => db.getCategoryBudgets(),
    ))!;
    expect(budgets.length, 1, reason: 'ميزانية واحدة محفوظة');
    expect(budgets.single.categoryId, 'food');

    final BudgetStore store = BudgetStore(open: () => db.database);
    await tester.pumpWidget(
      MaterialApp(
        theme: harnessTheme(Brightness.dark),
        home: BudgetHomePage(store: store, now: DateTime(2026, 12, 20)),
      ),
    );
    await settle(tester);

    // صف الأكل: 1,500 من 1,000 (600 أكل + 900 مطاعم).
    expect(find.byKey(const Key('budget-row-food')), findsOneWidget);
    final String foodAmount = tester
        .widget<MoneyText>(find.byKey(const Key('budget-amount-food')))
        .data;
    expect(foodAmount, contains('1,500'));
    expect(foodAmount, contains('1,000'));
    // المطاعم سطر تحت الأكل، بحد صفر.
    expect(find.byKey(const Key('budget-child-restaurants')), findsOneWidget);

    // الصف اللي من غير تصنيف: بيتقال عليه، ومش داخل في رقم الأكل.
    expect(find.byKey(const Key('budget-uncategorized')), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('budget-uncategorized'))).data,
      contains('1 صف'),
    );

    // تعديل الحد من الشاشة: 1000 → 1500.
    await tester.tap(find.byKey(const Key('budget-edit-food')));
    await settle(tester);
    await tester.enterText(find.byKey(const Key('budget-limit-field')), '1500');
    await tester.tap(find.byKey(const Key('budget-limit-save')));
    await settle(tester);

    final List<BudgetLimit> saved = (await tester.runAsync(
      () => db.getCategoryBudgets(),
    ))!;
    expect(saved.single.categoryId, 'food');
    expect(
      saved.single.monthlyLimit,
      closeTo(1500, 0.001),
      reason: 'الحد الجديد اتكتب في القاعدة من الشاشة',
    );
  });
}
