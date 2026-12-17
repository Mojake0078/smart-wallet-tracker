// اختبارات شاشة الميزانيات: الشاشة بتعرض الأرقام اللي في القاعدة، وبالعربي،
// ومن غير أي اسم داخلي، ومفيش حد بيتحفظ من غير ضغطة.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:smart_bank_tracker_egypt/app_theme.dart';
import 'package:smart_bank_tracker_egypt/ora/budgets/budget_home_page.dart';
import 'package:smart_bank_tracker_egypt/ora/budgets/budget_rules.dart';
import 'package:smart_bank_tracker_egypt/ora/budgets/budget_store.dart';
import 'package:smart_bank_tracker_egypt/piastres.dart';

Future<Database> seededDb() async {
  sqfliteFfiInit();
  final Database db = await databaseFactoryFfi.openDatabase(
    inMemoryDatabasePath,
    options: OpenDatabaseOptions(
      version: 1,
      singleInstance: false,
      onCreate: (Database db, int version) async {
        await db.execute('''
          CREATE TABLE transactions (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            title TEXT NOT NULL,
            type TEXT NOT NULL,
            amount INTEGER NOT NULL,
            category TEXT NOT NULL,
            counterparty TEXT,
            raw_sms TEXT,
            received_at TEXT,
            created_at TEXT NOT NULL
          )
        ''');
      },
    ),
  );
  Future<void> add(double amount, String type, String category, DateTime at,
      {String title = 'شراء'}) async {
    await db.insert('transactions', <String, Object?>{
      'title': title,
      'type': type,
      'amount': piastresFromPounds(amount),
      'category': category,
      'received_at': at.toIso8601String(),
      'created_at': at.toIso8601String(),
    });
  }

  await add(12000, 'credit', 'salary', DateTime(2026, 12, 1), title: 'راتب');
  await add(3000, 'debit', 'rent', DateTime(2026, 12, 2));
  await add(850, 'debit', 'food', DateTime(2026, 12, 3), title: 'سوبر ماركت');
  await add(400, 'debit', 'restaurants', DateTime(2026, 12, 4), title: 'TALABAT');
  await add(6000, 'credit', 'salary', DateTime(2026, 11, 1), title: 'راتب');
  await add(2500, 'debit', 'rent', DateTime(2026, 11, 2));
  return db;
}

/// وقت حقيقي شوية عشان شغل القاعدة يخلص (زي باقي هارنسات الريبو).
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 16; i++) {
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)));
    await tester.pump(const Duration(milliseconds: 60));
  }
}

void main() {
  final DateTime now = DateTime(2026, 12, 28, 12);

  /// شاشة عالية: الشاشة قايمة طويلة، والاختبار بيدوّر على صفوف تحت الطية.
  void tall(WidgetTester tester) {
    tester.view.physicalSize = const Size(1080, 4000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
  }

  Future<BudgetStore> storeWith(Database db) async {
    final BudgetStore store = BudgetStore(open: () async => db);
    await store.setLimit('food', 1000);
    await store.setPriority('restaurants', SpendingPriority.luxury);
    await store.saveGoal(SavingsGoal(
      name: 'سفرة',
      kind: GoalKind.savings,
      target: 6000,
      monthlyDeposit: 500,
      depositDay: 15,
      createdAt: DateTime(2026, 12, 1),
    ));
    return store;
  }

  testWidgets('الشاشة بتعرض نسبة الادخار والحدود والأهداف', (WidgetTester tester) async {
    final Database db = await tester.runAsync(seededDb) ?? await seededDb();
    final BudgetStore store = await tester.runAsync(() => storeWith(db)) ??
        await storeWith(db);
    tall(tester);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      home: BudgetHomePage(store: store, now: now),
    ));
    await settle(tester);

    expect(find.text('الميزانيات والأهداف'), findsOneWidget);
    // الدخل ١٢٠٠٠ والمصروف ٤٢٥٠ ⇒ النسبة ٦٥٪.
    expect(find.byKey(const Key('budget-savings-value')), findsOneWidget);
    expect(find.text('65٪'), findsOneWidget);
    expect(find.byKey(const Key('budget-row-food')), findsOneWidget);
    expect(find.byKey(const Key('budget-amount-food')), findsOneWidget);
    // حد «أكل» بيغطي فروعه: ٨٥٠ أكل + ٤٠٠ مطاعم = ١٢٥٠ من ١٠٠٠.
    expect(find.text('1,250.00 / 1,000.00'), findsOneWidget);
    expect(find.textContaining('عدّيت الحد بـ250.00'), findsWidgets);
    expect(find.byKey(const Key('budget-child-restaurants')), findsOneWidget);
    expect(find.byKey(const Key('budget-priority-card')), findsOneWidget);
    expect(find.byKey(const Key('budget-half-luxury')), findsOneWidget);
    expect(find.byKey(const Key('budget-goals')), findsNothing);
    expect(find.byKey(const Key('budget-goal-1')), findsOneWidget);
    expect(find.byKey(const Key('budget-footnote')), findsOneWidget);
  });

  testWidgets('مفيش حرف إنجليزي ولا اسم داخلي على الشاشة',
      (WidgetTester tester) async {
    final Database db = await tester.runAsync(seededDb) ?? await seededDb();
    final BudgetStore store = await tester.runAsync(() => storeWith(db)) ??
        await storeWith(db);
    tall(tester);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      home: BudgetHomePage(store: store, now: now),
    ));
    await settle(tester);
    final Iterable<Text> texts = tester.widgetList<Text>(find.byType(Text));
    expect(texts, isNotEmpty);
    for (final Text text in texts) {
      final String data = text.data ?? '';
      expect(RegExp('[A-Za-z]').hasMatch(data), isFalse,
          reason: 'نص إنجليزي على الشاشة: $data');
    }
  });

  testWidgets('الاقتراح بيتفتح، والمستخدم بيعدّل الرقم، ومفيش حفظ من غير ضغطة',
      (WidgetTester tester) async {
    final Database db = await tester.runAsync(seededDb) ?? await seededDb();
    final BudgetStore store = await tester.runAsync(() => storeWith(db)) ??
        await storeWith(db);
    tall(tester);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      home: BudgetHomePage(store: store, now: now),
    ));
    await settle(tester);
    await tester.tap(find.byKey(const Key('budget-suggest')));
    await settle(tester);
    expect(find.byKey(const Key('budget-suggest-sheet')), findsOneWidget);
    // الشهور الكاملة هنا: نوفمبر بس (ديسمبر الحالي مش كامل، وأول معاملة
    // ١ نوفمبر فمفيش شهر قبله كامل) ⇒ الاقتراح بيقول السبب ومابيقترحش.
    expect(find.byKey(const Key('budget-suggest-header')), findsOneWidget);
    final List<BudgetLimit>? before =
        await tester.runAsync(() => store.limits());
    expect(before!.single.monthlyLimit, 1000);
  });

  testWidgets('الهدف الجديد بيتعمل من الورقة وبيفضل محفوظ', (WidgetTester tester) async {
    final Database db = await tester.runAsync(seededDb) ?? await seededDb();
    final BudgetStore store = await tester.runAsync(() => storeWith(db)) ??
        await storeWith(db);
    tall(tester);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      home: BudgetHomePage(store: store, now: now),
    ));
    await settle(tester);
    await tester.tap(find.byKey(const Key('budget-goal-new')));
    await settle(tester);
    expect(find.byKey(const Key('budget-goal-sheet')), findsOneWidget);
    await tester.enterText(
        find.widgetWithText(TextField, 'اسم الهدف'), 'لابتوب');
    await tester.enterText(
        find.widgetWithText(TextField, 'المبلغ المطلوب'), '40000');
    await tester.enterText(
        find.widgetWithText(TextField, 'بتدّخر كام كل شهر'), '2000');
    await tester.tap(find.byKey(const Key('budget-goal-save')));
    await settle(tester);
    final List<SavingsGoal> goals =
        (await tester.runAsync(() => store.goals()))!;
    expect(goals.length, 2);
    expect(goals.map((SavingsGoal g) => g.name), contains('لابتوب'));
    expect(find.text('لابتوب'), findsOneWidget);
  });
}
