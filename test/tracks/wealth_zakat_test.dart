// الزكاة (البند 38): النصاب من سعر المستخدم، 2.5٪، واختياراته على الوعاء.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/instalments.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:smart_bank_tracker_egypt/tracks/wealth/wealth_models.dart';
import 'package:smart_bank_tracker_egypt/tracks/wealth/wealth_store.dart';
import 'package:smart_bank_tracker_egypt/tracks/wealth/zakat.dart';
import 'package:smart_bank_tracker_egypt/tracks/wealth/zakat_page.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../db_isolation.dart';
import '../shot_helper.dart';
import 'wealth_test_support.dart';

Map<String, dynamic> _account(double balance) => <String, dynamic>{
  'id': 1,
  'bank_name': 'بنك',
  'account_type': 'bank_current',
  'balance': balance,
  'closed_at': null,
};

WealthBreakdown _breakdown({
  double cash = 0,
  List<ManualAsset> assets = const <ManualAsset>[],
  List<GoldHolding> gold = const <GoldHolding>[],
  GoldRate? rate,
}) => computeWealth(
  accounts: <Map<String, dynamic>>[_account(cash)],
  plans: const <InstalmentPlan>[],
  manualAssets: assets,
  gold: gold,
  rate: rate,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  final GoldRate rate = GoldRate(
    perGram24: 6000,
    enteredAt: DateTime(2026, 12, 17),
  );

  group('حساب الزكاة', () {
    test('النصاب = 85 جرام × سعر الجرام اللي كتبه', () {
      final ZakatResult result = computeZakat(
        breakdown: _breakdown(cash: 100000),
        choices: const <String, bool>{},
        rate: rate,
      );
      expect(result.nisab, 85 * 6000);
      expect(result.aboveNisab, isFalse); // 510,000 > 100,000
      expect(result.due, 0);
    });

    test('فوق النصاب: 2.5٪ من الوعاء', () {
      final ZakatResult result = computeZakat(
        breakdown: _breakdown(cash: 600000),
        choices: const <String, bool>{},
        rate: rate,
      );
      expect(result.aboveNisab, isTrue);
      expect(result.due, closeTo(600000 * 0.025, 0.0001));
    });

    test('من غير سعر: مفيش نصاب ومفيش رقم مخترع', () {
      final ZakatResult result = computeZakat(
        breakdown: _breakdown(cash: 900000),
        choices: const <String, bool>{},
        rate: null,
      );
      expect(result.missingRate, isTrue);
      expect(result.nisab, isNull);
      expect(result.due, 0);
    });

    test('العقار بره الوعاء افتراضيًا، والمستخدم يقدر يدخّله', () {
      final WealthBreakdown breakdown = _breakdown(
        cash: 600000,
        assets: const <ManualAsset>[
          ManualAsset(
            id: 3,
            kind: 'real_estate',
            name: 'شقة',
            valueEgp: 2000000,
          ),
        ],
      );
      final ZakatResult byDefault = computeZakat(
        breakdown: breakdown,
        choices: const <String, bool>{},
        rate: rate,
      );
      expect(byDefault.eligibleTotal, 600000);
      expect(
        byDefault.lines
            .firstWhere((ZakatLine l) => l.key == 'asset:3')
            .included,
        isFalse,
      );

      final ZakatResult forced = computeZakat(
        breakdown: breakdown,
        choices: const <String, bool>{'asset:3': true},
        rate: rate,
      );
      expect(forced.eligibleTotal, 2600000);
    });

    test('الالتزامات مابتتخصمش من الوعاء', () {
      final WealthBreakdown breakdown = computeWealth(
        accounts: <Map<String, dynamic>>[
          _account(600000),
          <String, dynamic>{
            'id': 2,
            'bank_name': 'بنك',
            'account_type': 'credit_card',
            'balance': 300000,
            'closed_at': null,
          },
        ],
        plans: const <InstalmentPlan>[],
        manualAssets: const <ManualAsset>[],
        gold: const <GoldHolding>[],
        rate: rate,
      );
      final ZakatResult result = computeZakat(
        breakdown: breakdown,
        choices: const <String, bool>{},
        rate: rate,
      );
      expect(result.eligibleTotal, 600000);
      expect(result.due, 15000);
    });
  });

  group('شاشة الزكاة', () {
    setUpAll(isolateTestDatabases);
    setUpAll(() async {
      await app.DatabaseService.useInMemoryDatabaseForTesting();
      await loadAlexandria();
    });
    // كل اختبار بيبدأ بجداول المسار فاضية: الملف الواحد بيشارك قاعدة واحدة.
    setUp(() => WealthStore().clearAllForTesting());

    testWidgets('السعر اللي بيكتبه هو اللي الحساب ماشي بيه، وبيتحفظ بتاريخه', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.625;
      addTearDown(tester.view.reset);

      final WealthStore store = WealthStore();
      final DateTime now = DateTime(2026, 12, 17, 12);
      await tester.pumpWidget(
        MaterialApp(
          theme: harnessTheme(Brightness.dark),
          home: ZakatPage(
            store: store,
            now: () => now,
            loadAccounts: () async => <Map<String, dynamic>>[_account(600000)],
            loadPlans: () async => <InstalmentPlan>[],
          ),
        ),
      );
      await pumpUntilFound(tester, find.byKey(const Key('zakat-rate-field')));

      // قبل السعر: الشاشة بتقول محتاجة سعر، مش بتحسب.
      expect(find.byKey(const Key('zakat-nisab-missing')), findsOneWidget);
      expect(find.byKey(const Key('zakat-need-rate')), findsOneWidget);

      await tester.enterText(find.byKey(const Key('zakat-rate-field')), '6000');
      await tester.tap(find.byKey(const Key('zakat-rate-save')));
      await pumpUntilTrue(
        tester,
        () async => (await store.goldRate()) != null,
        reason: 'السعر ماتحفظش',
      );
      await pumpUntilFound(tester, find.byKey(const Key('zakat-nisab')));

      // 85 × 6000 = 510,000 نصاب، والوعاء 600,000، فالزكاة 15,000.
      expect(find.text('510,000.00 ج.م'), findsOneWidget);
      expect(find.text('15,000.00 ج.م'), findsOneWidget);

      final GoldRate? saved = await tester.runAsync<GoldRate?>(
        () => store.goldRate(),
      );
      expect(saved, isNotNull);
      expect(saved!.perGram24, 6000);
      expect(saved.enteredAt, now);
      // التاريخ ظاهر على الشاشة جنب السعر.
      expect(find.textContaining('كتبته يوم 17 ديسمبر'), findsOneWidget);
    });
  });
}
