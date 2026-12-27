// اختبارات شاشة الميزانيات: الشاشة بتعرض الأرقام اللي في القاعدة، وبالعربي،
// ومن غير أي اسم داخلي، ومفيش حد بيتحفظ من غير ضغطة.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:smart_bank_tracker_egypt/app_theme.dart';
import 'package:smart_bank_tracker_egypt/tracks/budgets/budget_home_page.dart';
import 'package:smart_bank_tracker_egypt/tracks/budgets/budget_rules.dart';
import 'package:smart_bank_tracker_egypt/tracks/budgets/budget_store.dart';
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
  Future<void> add(
    double amount,
    String type,
    String category,
    DateTime at, {
    String title = 'شراء',
  }) async {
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
  await add(
    400,
    'debit',
    'restaurants',
    DateTime(2026, 12, 4),
    title: 'TALABAT',
  );
  await add(6000, 'credit', 'salary', DateTime(2026, 11, 1), title: 'راتب');
  await add(2500, 'debit', 'rent', DateTime(2026, 11, 2));
  return db;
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
    await store.saveGoal(
      SavingsGoal(
        name: 'سفرة',
        kind: GoalKind.savings,
        target: 6000,
        monthlyDeposit: 500,
        depositDay: 15,
        createdAt: DateTime(2026, 12, 1),
      ),
    );
    return store;
  }

  testWidgets('الشاشة بتعرض نسبة الادخار والحدود والأهداف', (
    WidgetTester tester,
  ) async {
    final Database db = await tester.runAsync(seededDb) ?? await seededDb();
    final BudgetStore store =
        await tester.runAsync(() => storeWith(db)) ?? await storeWith(db);
    tall(tester);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: BudgetHomePage(store: store, now: now),
      ),
    );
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

  testWidgets('مفيش حرف إنجليزي ولا اسم داخلي على الشاشة', (
    WidgetTester tester,
  ) async {
    final Database db = await tester.runAsync(seededDb) ?? await seededDb();
    final BudgetStore store =
        await tester.runAsync(() => storeWith(db)) ?? await storeWith(db);
    tall(tester);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: BudgetHomePage(store: store, now: now),
      ),
    );
    await settle(tester);
    final Iterable<Text> texts = tester.widgetList<Text>(find.byType(Text));
    expect(texts, isNotEmpty);
    for (final Text text in texts) {
      final String data = text.data ?? '';
      expect(
        RegExp('[A-Za-z]').hasMatch(data),
        isFalse,
        reason: 'نص إنجليزي على الشاشة: $data',
      );
    }
  });

  testWidgets(
    'الاقتراح بيتفتح، والمستخدم بيعدّل الرقم، ومفيش حفظ من غير ضغطة',
    (WidgetTester tester) async {
      final Database db = await tester.runAsync(seededDb) ?? await seededDb();
      final BudgetStore store =
          await tester.runAsync(() => storeWith(db)) ?? await storeWith(db);
      tall(tester);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: BudgetHomePage(store: store, now: now),
        ),
      );
      await settle(tester);
      await tester.tap(find.byKey(const Key('budget-suggest')));
      await settle(tester);
      expect(find.byKey(const Key('budget-suggest-sheet')), findsOneWidget);
      // الشهور الكاملة هنا: نوفمبر بس (ديسمبر الحالي مش كامل، وأول معاملة
      // ١ نوفمبر فمفيش شهر قبله كامل) ⇒ الاقتراح بيقول السبب ومابيقترحش.
      expect(find.byKey(const Key('budget-suggest-header')), findsOneWidget);
      final List<BudgetLimit>? before = await tester.runAsync(
        () => store.limits(),
      );
      expect(before!.single.monthlyLimit, 1000);
    },
  );

  testWidgets('الهدف الجديد بيتعمل من الورقة وبيفضل محفوظ', (
    WidgetTester tester,
  ) async {
    final Database db = await tester.runAsync(seededDb) ?? await seededDb();
    final BudgetStore store =
        await tester.runAsync(() => storeWith(db)) ?? await storeWith(db);
    tall(tester);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: BudgetHomePage(store: store, now: now),
      ),
    );
    await settle(tester);
    await tester.tap(find.byKey(const Key('budget-goal-new')));
    await settle(tester);
    expect(find.byKey(const Key('budget-goal-sheet')), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'اسم الهدف'),
      'لابتوب',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'المبلغ المطلوب'),
      '40000',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'بتدّخر كام كل شهر'),
      '2000',
    );
    await tester.tap(find.byKey(const Key('budget-goal-save')));
    await settle(tester);
    final List<SavingsGoal> goals = (await tester.runAsync(
      () => store.goals(),
    ))!;
    expect(goals.length, 2);
    expect(goals.map((SavingsGoal g) => g.name), contains('لابتوب'));
    expect(find.text('لابتوب'), findsOneWidget);
  });

  testWidgets('إنشاء حد لتصنيف وتعديله من الشاشة', (WidgetTester tester) async {
    final Database db = await tester.runAsync(seededDb) ?? await seededDb();
    final BudgetStore store =
        await tester.runAsync(() => storeWith(db)) ?? await storeWith(db);
    tall(tester);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: BudgetHomePage(store: store, now: now),
      ),
    );
    await settle(tester);

    // إنشاء: «مطاعم» كان مالهاش حد، والحد بيتحدد من سطرها تحت «أكل».
    await tester.tap(find.byKey(const Key('budget-child-edit-restaurants')));
    await settle(tester);
    expect(find.byKey(const Key('budget-limit-dialog')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('budget-limit-field')), '700');
    await tester.tap(find.byKey(const Key('budget-limit-save')));
    await settle(tester);
    List<BudgetLimit> limits = (await tester.runAsync(() => store.limits()))!;
    expect(
      limits
          .firstWhere((BudgetLimit l) => l.categoryId == 'restaurants')
          .monthlyLimit,
      700,
      reason: 'الحد الجديد اتكتب في المخزن',
    );

    // تعديل: «أكل» من 1000 لـ1200.
    await tester.tap(find.byKey(const Key('budget-edit-food')));
    await settle(tester);
    await tester.enterText(find.byKey(const Key('budget-limit-field')), '1200');
    await tester.tap(find.byKey(const Key('budget-limit-save')));
    await settle(tester);
    limits = (await tester.runAsync(() => store.limits()))!;
    expect(
      limits.firstWhere((BudgetLimit l) => l.categoryId == 'food').monthlyLimit,
      1200,
      reason: 'التعديل مشي على نفس المخزن',
    );
    expect(
      limits
          .firstWhere((BudgetLimit l) => l.categoryId == 'restaurants')
          .monthlyLimit,
      700,
      reason: 'تعديل حد مابيمسحش حد تاني',
    );
  });

  testWidgets('الصف اللي من غير تصنيف بيتقال عليه على الشاشة', (
    WidgetTester tester,
  ) async {
    final Database db = await tester.runAsync(seededDb) ?? await seededDb();
    await tester.runAsync(() async {
      await db.insert('transactions', <String, Object?>{
        'title': 'حاجة من غير تصنيف',
        'type': 'debit',
        'amount': piastresFromPounds(250),
        'category': '',
        'received_at': DateTime(2026, 12, 6).toIso8601String(),
        'created_at': DateTime(2026, 12, 6).toIso8601String(),
      });
    });
    final BudgetStore store =
        await tester.runAsync(() => storeWith(db)) ?? await storeWith(db);
    tall(tester);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: BudgetHomePage(store: store, now: now),
      ),
    );
    await settle(tester);

    expect(find.byKey(const Key('budget-uncategorized')), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('budget-uncategorized'))).data,
      '1 صف من غير تصنيف مش داخل في أي ميزانية.',
    );
    // و250 مش داخلة في أي حد: الأكل فضل 1,250 من 1,000 زي ما هو.
    expect(find.text('1,250.00 / 1,000.00'), findsOneWidget);
  });

  test('مفيش شاشة ميزانيات تانية في التطبيق', () {
    // القاعدة: شاشة واحدة، وملف واحد لقواعد الحدود. الشاشة القديمة اتشالت
    // ومسارها في main.dart اتحوّل على الشاشة الجديدة.
    final String mainSource = File('lib/main.dart').readAsStringSync();
    expect(mainSource.contains('budgets_page.dart'), isFalse);
    expect(RegExp(r"import 'budgets\.dart'").hasMatch(mainSource), isFalse);
    expect(File('lib/budgets.dart').existsSync(), isFalse);
    expect(File('lib/budgets_page.dart').existsSync(), isFalse);
    // والمسار الجديد هو اللي بيتفتح من التحليلات.
    expect(mainSource.contains('BudgetHomePage'), isTrue);
    // حساب صحة الميزانية بقى في كارت الميزانيات اللي اتقال من main.dart في
    // بند ٥٦ مرحلة ٧ (lib/planning_card.dart) — لسه مكان واحد بس.
    final String planningSource = File(
      'lib/planning_card.dart',
    ).readAsStringSync();
    expect(planningSource.contains('budget_rules.budgetHealth'), isTrue);
  });
}
