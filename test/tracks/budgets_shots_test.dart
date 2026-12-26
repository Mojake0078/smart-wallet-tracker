// لقطات شاشة مسار الميزانيات، بتتولد من الرندر نفسه (مش صور مرسومة بإيد)
// وبتتسلّم مع اليد: الصور في test/failures/ora-shots (مستثناة من git)، ومش
// جزء من الـsuite المرجعي.
import 'dart:io';

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/app_theme.dart';
import 'package:smart_bank_tracker_egypt/tracks/budgets/budget_home_page.dart';
import 'package:smart_bank_tracker_egypt/tracks/budgets/budget_rules.dart';
import 'package:smart_bank_tracker_egypt/tracks/budgets/budget_store.dart';
import 'package:smart_bank_tracker_egypt/piastres.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../shot_helper.dart';

Future<Database> shotDb() async {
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
    String? counterparty,
  }) async {
    await db.insert('transactions', <String, Object?>{
      'title': title,
      'type': type,
      'amount': piastresFromPounds(amount),
      'category': category,
      'counterparty': counterparty,
      'received_at': at.toIso8601String(),
      'created_at': at.toIso8601String(),
    });
  }

  // شهور كاملة قبل ديسمبر عشان الاقتراح يشتغل.
  await add(9000, 'credit', 'salary', DateTime(2026, 8, 25), title: 'راتب');
  for (final int m in <int>[9, 10, 11]) {
    await add(11000, 'credit', 'salary', DateTime(2026, m, 1), title: 'راتب');
    await add(3200, 'debit', 'rent', DateTime(2026, m, 2), title: 'إيجار');
    await add(1500, 'debit', 'food', DateTime(2026, m, 5), title: 'سوبر ماركت');
    await add(
      900,
      'debit',
      'restaurants',
      DateTime(2026, m, 9),
      title: 'TALABAT',
    );
    await add(300, 'debit', 'coffee', DateTime(2026, m, 12), title: 'قهوة');
    await add(700, 'debit', 'transport', DateTime(2026, m, 14), title: 'أوبر');
  }
  await add(12000, 'credit', 'salary', DateTime(2026, 12, 1), title: 'راتب');
  await add(3200, 'debit', 'rent', DateTime(2026, 12, 2), title: 'إيجار');
  await add(1850, 'debit', 'food', DateTime(2026, 12, 4), title: 'سوبر ماركت');
  await add(
    1250,
    'debit',
    'restaurants',
    DateTime(2026, 12, 6),
    title: 'TALABAT',
  );
  await add(420, 'debit', 'coffee', DateTime(2026, 12, 8), title: 'قهوة');
  await add(650, 'debit', 'transport', DateTime(2026, 12, 9), title: 'أوبر');
  await add(2400, 'debit', 'shopping', DateTime(2026, 12, 11), title: 'نون');
  await add(
    500,
    'debit',
    'savings',
    DateTime(2026, 12, 15),
    title: 'تحويل لمدخراتي',
  );
  return db;
}

Future<void> settle(WidgetTester tester, {int rounds = 16}) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 60)),
    );
    await tester.pump(const Duration(milliseconds: 60));
  }
}

Future<void> shot(WidgetTester tester, String name) async {
  // نفس مسار مخرجات اللقطات الفاشلة، وهو مستثنى من git: اللقطات دليل
  // بيتسلّم مع اليد، مش ملف بيتكومّت.
  final Directory dir = Directory('../failures/ora-shots')
    ..createSync(recursive: true);
  expect(dir.existsSync(), isTrue);
  final bool previous = autoUpdateGoldenFiles;
  autoUpdateGoldenFiles = true;
  try {
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../failures/ora-shots/$name.png'),
    );
  } finally {
    autoUpdateGoldenFiles = previous;
  }
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 120)),
  );
}

Future<void> _loadFont(String path, String family) async {
  final File file = File(path);
  if (!file.existsSync()) return;
  final FontLoader loader = FontLoader(family)
    ..addFont(
      Future<ByteData>.value(
        ByteData.view(Uint8List.fromList(file.readAsBytesSync()).buffer),
      ),
    );
  await loader.load();
}

void main() {
  final DateTime now = DateTime(2026, 12, 17, 12);

  Future<BudgetStore> seed() async {
    final Database db = await shotDb();
    final BudgetStore store = BudgetStore(open: () async => db);
    await store.setLimit('food', 4000);
    await store.setLimit('restaurants', 1000);
    await store.setLimit('transport', 700);
    await store.setLimit('shopping', 2000);
    await store.saveGoal(
      SavingsGoal(
        name: 'صندوق الطوارئ',
        kind: GoalKind.emergency,
        target: 30000,
        monthlyDeposit: 1000,
        depositDay: 1,
        openingBalance: 6000,
        createdAt: DateTime(2026, 9, 1),
      ),
    );
    await store.saveGoal(
      SavingsGoal(
        name: 'لابتوب جديد',
        kind: GoalKind.savings,
        target: 40000,
        monthlyDeposit: 2000,
        depositDay: 5,
        createdAt: DateTime(2026, 10, 1),
      ),
    );
    return store;
  }

  Future<void> open(
    WidgetTester tester,
    BudgetStore store,
    Brightness b,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: b == Brightness.dark ? AppTheme.dark() : AppTheme.light(),
        home: BudgetHomePage(store: store, now: now),
      ),
    );
    await settle(tester);
  }

  setUpAll(() async {
    // الخطوط في setUpAll زي باقي هارنسات الريبو: التحميل جوه الاختبار
    // بيوصل متأخر، والأيقونات بتترسم مربع فاضي.
    await loadAlexandria();
    await _loadFont(
      '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',
      'Roboto',
    );
    await _loadFont(
      '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',
      'Roboto',
    );
    await _loadFont('assets/fonts/phosphor/Phosphor-Regular.ttf', 'Phosphor');
    await _loadFont('assets/fonts/phosphor/Phosphor-Fill.ttf', 'PhosphorFill');
  });

  testWidgets('لقطات شاشة الميزانيات', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final BudgetStore store = (await tester.runAsync(seed))!;
    await open(tester, store, Brightness.light);
    await shot(tester, 'budgets-01-main-light');

    await tester.drag(find.byType(ListView).first, const Offset(0, -900));
    await settle(tester, rounds: 6);
    await shot(tester, 'budgets-02-goals-light');

    await open(tester, store, Brightness.dark);
    await shot(tester, 'budgets-03-main-dark');

    // ورقة الاقتراح.
    await open(tester, store, Brightness.light);
    await tester.tap(find.byKey(const Key('budget-suggest')));
    await settle(tester);
    await shot(tester, 'budgets-04-suggestions');
    await tester.tapAt(const Offset(20, 20));
    await settle(tester, rounds: 6);

    // ورقة الأساسي والكمالي.
    await tester.tap(find.byKey(const Key('budget-priority-edit')));
    await settle(tester);
    await shot(tester, 'budgets-05-priorities');
    await tester.tapAt(const Offset(20, 20));
    await settle(tester, rounds: 6);

    // ورقة هدف جديد.
    await tester.tap(find.byKey(const Key('budget-goal-new')));
    await settle(tester);
    await tester.enterText(
      find.widgetWithText(TextField, 'اسم الهدف'),
      'سفرة الصيف',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'المبلغ المطلوب'),
      '30000',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'بتدّخر كام كل شهر'),
      '1500',
    );
    await tester.pump(const Duration(milliseconds: 200));
    await shot(tester, 'budgets-06-new-goal');
    await tester.tapAt(const Offset(20, 20));
    await settle(tester, rounds: 6);

    // تفاصيل صندوق الطوارئ.
    await tester.drag(find.byType(ListView).first, const Offset(0, -900));
    await settle(tester, rounds: 6);
    final Finder fund = find.text('صندوق الطوارئ').first;
    await tester.tap(fund);
    await settle(tester);
    await shot(tester, 'budgets-07-emergency-detail');
  });
}
