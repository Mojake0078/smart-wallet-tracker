// بند ٣٥ — الاتجاه والخطوط والأرقام اللاتينية وسط العربي، والتنقل بين لغتين.
//
// اللي بيتأكد:
//  - الثيم بيحمل خط التطبيق (IBMPlexSansArabic) واتجاه الشاشة RTL.
//  - الأرقام على الشاشة لاتينية (0-9) مش هندية-عربية (٠-٩)، حتى وسط نص عربي.
//  - التقرير الشهري بيتنقل بين العربي والإنجليزي فعلًا: نفس الشهر بيتكتب
//    «ديسمبر 2026» في العربي و«December 2026» في الإنجليزي، والعناوين بتتبدل.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/app_theme.dart';
import 'package:smart_bank_tracker_egypt/budgets.dart';
import 'package:smart_bank_tracker_egypt/budgets_page.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:smart_bank_tracker_egypt/monthly_report_page.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../db_isolation.dart';
import '../shot_helper.dart';

Future<void> _insert(app.DatabaseService db, {required double amount, required String category}) async {
  final Database raw = await db.database;
  await raw.insert('transactions', <String, Object?>{
    'account_id': null,
    'title': 'سوبر ماركت',
    'type': 'debit',
    'amount': amount,
    'category': category,
    'raw_sms': 'x',
    'source_sender': 'CIB',
    'received_at': '2026-12-05T20:00:00.000',
    'dedupe_key': 'v35-$category',
    'created_at': '2026-12-05T20:00:00.000',
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  final app.DatabaseService db = app.DatabaseService.instance;

  test('ثيم التطبيق: خط عربي واحد للعربي واللاتيني', () {
    final ThemeData theme = AppTheme.dark();
    expect(AppTheme.fontFamily, 'IBMPlexSansArabic');
    expect(theme.textTheme.bodyMedium?.fontFamily, AppTheme.fontFamily);
  });

  testWidgets('شاشة عربية: اتجاه RTL وأرقام لاتينية', (WidgetTester tester) async {
    await tester.runAsync(() async {
      await db.clearAllForTesting();
      await _insert(db, amount: 600, category: 'food');
    });
    final List<Map<String, dynamic>> rows =
        (await tester.runAsync(() => db.getTransactions()))!;

    await tester.pumpWidget(MaterialApp(
      theme: harnessTheme(Brightness.dark),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: BudgetsPage(
          budgets: const <CategoryBudget>[
            CategoryBudget(categoryId: 'food', monthlyLimit: 1000),
          ],
          transactions: rows,
          onSave: (String id, double limit) async {},
        ),
      ),
    ));
    await tester.pumpAndSettle();

    final BuildContext ctx = tester.element(find.byType(BudgetsPage));
    expect(Directionality.of(ctx), TextDirection.rtl);

    final String amountText =
        tester.widget<Text>(find.byKey(const Key('budget-amount-food'))).data!;
    expect(RegExp(r'[0-9]').hasMatch(amountText), isTrue,
        reason: 'الأرقام لاتينية: $amountText');
    expect(RegExp(r'[٠-٩]').hasMatch(amountText), isFalse,
        reason: 'مفيش أرقام هندية-عربية: $amountText');
    // والعنوان عربي جنب الأرقام اللاتينية.
    expect(
      tester.widget<Text>(find.byKey(const Key('budget-row-food'))).data,
      'أكل',
    );
  });

  testWidgets('التقرير بيتنقل بين العربي والإنجليزي', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    await tester.runAsync(() async {
      await db.clearAllForTesting();
      await _insert(db, amount: 600, category: 'food');
    });

    await tester.pumpWidget(MaterialApp(
      theme: harnessTheme(Brightness.dark),
      home: MonthlyReportPage(
        load: () => db.getTransactions(),
        now: DateTime(2026, 12, 20),
        share: (List<dynamic> files, String subject) async {},
      ),
    ));
    for (var i = 0; i < 6; i++) {
      await tester
          .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(
      tester.widget<Text>(find.byKey(const Key('report-month-label'))).data,
      contains('ديسمبر 2026'),
    );
    expect(find.text('الدخل'), findsOneWidget);

    await tester.tap(find.byKey(const Key('report-language-en')));
    await tester.pump();
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
    await tester.pump(const Duration(milliseconds: 100));

    expect(
      tester.widget<Text>(find.byKey(const Key('report-month-label'))).data,
      contains('December 2026'),
    );
    expect(find.text('Income'), findsOneWidget);
    expect(find.text('الدخل'), findsNothing);
  });
}
