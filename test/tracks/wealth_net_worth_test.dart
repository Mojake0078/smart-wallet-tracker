// صافي الثروة (البند 33): الحساب، والحالات اللي الرقم فيها ناقص، والشاشة.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/instalments.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:smart_bank_tracker_egypt/money_format.dart';
import 'package:smart_bank_tracker_egypt/tracks/wealth/wealth_models.dart';
import 'package:smart_bank_tracker_egypt/tracks/wealth/wealth_page.dart';
import 'package:smart_bank_tracker_egypt/tracks/wealth/wealth_store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../db_isolation.dart';
import '../shot_helper.dart';
import 'wealth_test_support.dart';

InstalmentPlan _plan({
  required int id,
  required double monthly,
  required int count,
  required int paid,
}) {
  return InstalmentPlan(
    id: id,
    providerName: 'خطة $id',
    providerMark: 'V',
    monthlyAmount: monthly,
    instalmentCount: count,
    paidCount: paid,
    startDate: DateTime(2026, 6, 1),
    purchasePrice: monthly * count,
  );
}

Map<String, dynamic> _account(String type, double balance) => <String, dynamic>{
  'id': 1,
  'bank_name': 'بنك',
  'account_type': type,
  'balance': balance,
  'closed_at': null,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  group('حساب الثروة', () {
    test('الفلوس في الحسابات بتستثني كروت الائتمان، والكروت بتبقى التزام', () {
      final WealthBreakdown breakdown = computeWealth(
        accounts: <Map<String, dynamic>>[
          _account('bank_current', 18619),
          _account('wallet', 1400),
          _account('credit_card', 48759.50),
        ],
        plans: <InstalmentPlan>[],
        manualAssets: const <ManualAsset>[],
        gold: const <GoldHolding>[],
        rate: null,
      );
      expect(breakdown.assetsTotal, 20019);
      expect(breakdown.debtsTotal, 48759.50);
      expect(breakdown.net, closeTo(-28740.50, 0.001));
      // الكارت مايتحسبش أصل ولا بيتحسب مرتين.
      expect(breakdown.linesOf(WealthKind.cash).length, 1);
    });

    test('الأقساط الشغالة بتبقى التزام بالباقي مش بالإجمالي', () {
      final WealthBreakdown breakdown = computeWealth(
        accounts: <Map<String, dynamic>>[_account('bank_current', 10000)],
        plans: <InstalmentPlan>[
          _plan(id: 1, monthly: 1000, count: 10, paid: 4),
          _plan(id: 2, monthly: 500, count: 6, paid: 6),
        ],
        manualAssets: const <ManualAsset>[],
        gold: const <GoldHolding>[],
        rate: null,
      );
      // الخطة الأولى: 6 أقساط باقية × 1000. التانية خلصت، مش داخلة.
      expect(breakdown.debtsTotal, 6000);
      expect(breakdown.net, 4000);
    });

    test('الذهب بيتحسب بسعر الجرام اللي المستخدم كتبه، بنسبة العيار', () {
      final WealthBreakdown breakdown = computeWealth(
        accounts: const <Map<String, dynamic>>[],
        plans: const <InstalmentPlan>[],
        manualAssets: const <ManualAsset>[],
        gold: const <GoldHolding>[
          GoldHolding(id: 1, karat: 24, grams: 10),
          GoldHolding(id: 2, karat: 21, grams: 20),
        ],
        rate: GoldRate(perGram24: 6000, enteredAt: DateTime(2026, 12, 17)),
      );
      // 10 × 6000 + 20 × 6000×(21/24) = 60,000 + 105,000.
      expect(breakdown.assetsTotal, 165000);
      expect(breakdown.incomplete, isFalse);
    });

    test('الذهب من غير سعر بيتعلّم ناقص، ومابيتحسبش صفر كأنه ولا حاجة', () {
      final WealthBreakdown breakdown = computeWealth(
        accounts: const <Map<String, dynamic>>[],
        plans: const <InstalmentPlan>[],
        manualAssets: const <ManualAsset>[],
        gold: const <GoldHolding>[GoldHolding(id: 1, karat: 21, grams: 12)],
        rate: null,
      );
      expect(breakdown.incomplete, isTrue);
      expect(breakdown.assets.single.missingRate, isTrue);
    });

    test('التوزيع بيجمع 100٪', () {
      final WealthBreakdown breakdown = computeWealth(
        accounts: <Map<String, dynamic>>[_account('bank_current', 50000)],
        plans: const <InstalmentPlan>[],
        manualAssets: const <ManualAsset>[
          ManualAsset(id: 7, kind: 'real_estate', name: 'شقة', valueEgp: 50000),
        ],
        gold: const <GoldHolding>[],
        rate: null,
      );
      final double sum = breakdown.allocation.fold<double>(
        0,
        (double total, AllocationSlice s) => total + s.share,
      );
      expect(sum, closeTo(1, 0.0001));
      expect(breakdown.allocation.first.share, closeTo(0.5, 0.0001));
    });

    test('الاتجاه محتاج لقطتين على الأقل', () {
      expect(trendFrom(const <WealthSnapshot>[]), isNull);
      expect(
        trendFrom(<WealthSnapshot>[
          const WealthSnapshot(
            day: '2026-12-17',
            netEgp: 100,
            assetsEgp: 100,
            debtsEgp: 0,
          ),
        ]),
        isNull,
      );
      final WealthTrend? trend = trendFrom(<WealthSnapshot>[
        const WealthSnapshot(
          day: '2026-12-17',
          netEgp: 120000,
          assetsEgp: 150000,
          debtsEgp: 30000,
        ),
        const WealthSnapshot(
          day: '2026-12-03',
          netEgp: 100000,
          assetsEgp: 130000,
          debtsEgp: 30000,
        ),
      ]);
      expect(trend, isNotNull);
      expect(trend!.change, 20000);
      expect(trend.days, 14);
    });
  });

  group('شاشة الثروة', () {
    setUpAll(isolateTestDatabases);
    setUpAll(() async {
      await app.DatabaseService.useInMemoryDatabaseForTesting();
      await loadAlexandria();
    });
    // كل اختبار بيبدأ بجداول المسار فاضية: الملف الواحد بيشارك قاعدة واحدة.
    setUp(() => WealthStore().clearAllForTesting());

    testWidgets('بتعرض الصافي وتكتب اللقطة اليومية', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.625;
      addTearDown(tester.view.reset);

      final WealthStore store = WealthStore();
      final DateTime now = DateTime(2026, 12, 17, 12);
      await tester.runAsync(() async {
        await store.addAsset(
          kind: 'certificates',
          name: 'شهادة',
          valueEgp: 100000,
          now: now,
        );
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: harnessTheme(Brightness.dark),
          home: WealthPage(
            store: store,
            now: () => now,
            loadAccounts: () async => <Map<String, dynamic>>[
              _account('bank_current', 18619.44),
            ],
            loadPlans: () async => <InstalmentPlan>[
              _plan(id: 1, monthly: 1000, count: 10, paid: 4),
            ],
          ),
        ),
      );
      await pumpUntilFound(tester, find.byKey(const Key('wealth-net')));

      // 18,619.44 + 100,000 − 6,000 = 112,619.44
      expect(
        tester.widget<MoneyText>(find.byKey(const Key('wealth-net'))).data,
        '112,619.44 ج.م',
      );
      // الصف بيتلاقى باسمه مش بمعرّفه: المعرّف بيزيد بين الاختبارات.
      expect(find.text('شهادة'), findsOneWidget);
      expect(find.byKey(const Key('wealth-debt-instalments')), findsOneWidget);

      final List<WealthSnapshot> snapshots =
          await tester.runAsync(() => store.snapshots()) ?? <WealthSnapshot>[];
      expect(snapshots.length, 1);
      expect(snapshots.single.day, '2026-12-17');
      expect(snapshots.single.netEgp, closeTo(112619.44, 0.01));
    });

    testWidgets('إضافة أصل من الشيت بتغيّر الرقم', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.625;
      addTearDown(tester.view.reset);

      final WealthStore store = WealthStore();
      final DateTime now = DateTime(2026, 12, 17, 12);
      await tester.pumpWidget(
        MaterialApp(
          theme: harnessTheme(Brightness.dark),
          home: WealthPage(
            store: store,
            now: () => now,
            loadAccounts: () async => <Map<String, dynamic>>[
              _account('bank_current', 1000),
            ],
            loadPlans: () async => <InstalmentPlan>[],
          ),
        ),
      );
      await pumpUntilFound(tester, find.byKey(const Key('wealth-net')));
      expect(
        tester.widget<MoneyText>(find.byKey(const Key('wealth-net'))).data,
        '1,000.00 ج.م',
      );

      await tester.tap(find.byKey(const Key('wealth-add-asset')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('asset-name')), 'شقة');
      await tester.enterText(find.byKey(const Key('asset-value')), '250000');
      await tester.tap(find.byKey(const Key('asset-kind-real_estate')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('asset-save')));
      await pumpUntilTrue(
        tester,
        () async => (await store.assets()).isNotEmpty,
        reason: 'الأصل ماتحفظش في قاعدة البيانات',
      );
      // MoneyText بيرسم Text جوّاه، فبنستنى النص اللي على الشاشة نفسه.
      await pumpUntilText(
        tester,
        find.descendant(
          of: find.byKey(const Key('wealth-net')),
          matching: find.byType(Text),
        ),
        '251,000.00 ج.م',
      );

      // الصف نفسه تحت الكروت، فالليست بيبنيه لما نوصل له.
      await tester.scrollUntilVisible(
        find.text('شقة'),
        220,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('شقة'), findsOneWidget);
    });
  });
}
