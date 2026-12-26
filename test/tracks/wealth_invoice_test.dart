// فاتورة الصاغة (البند 37): الصورة بتتربط، والأرقام هو اللي بيكتبها،
// والفحص بيسأل لما الحساب مش مطابق.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:smart_bank_tracker_egypt/tracks/wealth/gold_invoice_page.dart';
import 'package:smart_bank_tracker_egypt/tracks/wealth/invoice_photo_store.dart';
import 'package:smart_bank_tracker_egypt/tracks/wealth/purchase_check.dart';
import 'package:smart_bank_tracker_egypt/tracks/wealth/wealth_store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../db_isolation.dart';
import '../shot_helper.dart';
import 'wealth_test_support.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  final GoldRate rate = GoldRate(
    perGram24: 6000,
    enteredAt: DateTime(2026, 12, 17),
  );

  group('فحص أرقام الفاتورة', () {
    test('الحساب المطابق مابيسألش', () {
      // 2 جرام عيار 21 = 2 × 6000×(21/24) = 10,500، والمبلغ 10,500.
      final PurchaseCheck check = checkPurchase(
        amount: 10500,
        grams: 2,
        karat: 21,
        rate: rate,
      );
      expect(check.ok, isTrue);
      expect(check.expectedTotal, closeTo(10500, 0.01));
    });

    test('المبلغ أعلى من قيمة الذهب: بيقول إن فيه مصنعية مش مكتوبة', () {
      final PurchaseCheck check = checkPurchase(
        amount: 12000,
        grams: 2,
        karat: 21,
        rate: rate,
      );
      expect(check.ok, isFalse);
      expect(check.issues.single, contains('مصنعية'));
    });

    test('بمصنعية مكتوبة الحساب يطابق', () {
      final PurchaseCheck check = checkPurchase(
        amount: 12000,
        grams: 2,
        karat: 21,
        makingCharge: 1500,
        rate: rate,
      );
      expect(check.ok, isTrue);
    });

    test('الحساب الغلط بيتقال بأرقامه، مش بيتصلّح بالسكوت', () {
      final PurchaseCheck check = checkPurchase(
        amount: 9000,
        grams: 2,
        karat: 21,
        makingCharge: 1500,
        rate: rate,
      );
      expect(check.ok, isFalse);
      expect(check.issues.single, contains('12,000.00'));
      expect(check.issues.single, contains('9,000.00'));
      expect(check.issues.single, contains('مصنعية'));
    });

    test('وزن صفر ومبلغ صفر بيترفضوا', () {
      final PurchaseCheck check = checkPurchase(
        amount: 0,
        grams: 0,
        karat: 21,
        rate: rate,
      );
      expect(check.ok, isFalse);
      expect(check.issues.length, 2);
    });

    test('من غير سعر جرام: مفيش فحص حساب، والفحص بيقول كده', () {
      final PurchaseCheck check = checkPurchase(
        amount: 9000,
        grams: 2,
        karat: 21,
        rate: null,
      );
      expect(check.ok, isTrue);
      expect(check.expectedTotal, isNull);
      expect(check.rateUsed, isNull);
    });
  });

  group('شاشة فاتورة الصاغة', () {
    setUpAll(isolateTestDatabases);
    setUpAll(() async {
      await app.DatabaseService.useInMemoryDatabaseForTesting();
      await loadAlexandria();
    });
    // كل اختبار بيبدأ بجداول المسار فاضية: الملف الواحد بيشارك قاعدة واحدة.
    setUp(() => WealthStore().clearAllForTesting());

    testWidgets('بتقول بصراحة إنها مابتقراش الفاتورة', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.625;
      addTearDown(tester.view.reset);

      final WealthStore store = WealthStore();
      await tester.pumpWidget(
        MaterialApp(
          theme: harnessTheme(Brightness.dark),
          home: GoldInvoicePage(
            store: store,
            now: () => DateTime(2026, 12, 17, 12),
          ),
        ),
      );
      await pumpUntilFound(tester, find.byKey(const Key('invoice-honesty')));
      expect(find.byKey(const Key('invoice-honesty')), findsOneWidget);
      expect(find.byKey(const Key('invoice-no-rate')), findsOneWidget);
    });

    testWidgets('الصورة بتتربط، والمبلغ بيتحفظ، والوزن بيدخل الثروة', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.625;
      addTearDown(tester.view.reset);

      final Directory temp = Directory.systemTemp.createTempSync(
        'ora_invoice_',
      );
      addTearDown(() => temp.deleteSync(recursive: true));

      final WealthStore store = WealthStore();
      final DateTime now = DateTime(2026, 12, 17, 12);
      await tester.runAsync(() async {
        await store.saveGoldRate(6000, now: now);
      });

      // صورة صغيرة: أقل بايتات PNG صالحة للعرض.
      final List<int> png = <int>[
        0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, //
        0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
        0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
        0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
        0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41,
        0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
        0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00,
        0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
        0x42, 0x60, 0x82,
      ];

      await tester.pumpWidget(
        MaterialApp(
          theme: harnessTheme(Brightness.dark),
          home: GoldInvoicePage(
            store: store,
            photoStore: InvoicePhotoStore(baseDirectory: temp.path),
            now: () => now,
            pickImage: () async => png,
          ),
        ),
      );
      await pumpUntilFound(tester, find.byKey(const Key('invoice-save')));

      await tester.tap(find.byKey(const Key('invoice-pick-photo')));
      await pumpUntilFound(
        tester,
        find.byKey(const Key('invoice-photo-preview')),
      );

      await tester.enterText(find.byKey(const Key('invoice-amount')), '12000');
      await tester.enterText(find.byKey(const Key('invoice-grams')), '2');
      await tester.tap(find.byKey(const Key('invoice-karat-21')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('invoice-save')));
      await tester.pumpAndSettle();

      // 12,000 مقابل 10,500 قيمة ذهب: الشاشة بتسأل، مش بتحفظ في السر.
      expect(find.byKey(const Key('invoice-issues-dialog')), findsOneWidget);
      expect(find.byKey(const Key('invoice-review')), findsOneWidget);
      await tester.tap(find.byKey(const Key('invoice-save-anyway')));
      await pumpUntilTrue(
        tester,
        () async => (await store.purchases()).isNotEmpty,
        reason: 'الفاتورة ماتحفظتش',
      );

      final List<GoldPurchase> purchases =
          await tester.runAsync(() => store.purchases()) ?? <GoldPurchase>[];
      expect(purchases.length, 1);
      expect(purchases.single.amountEgp, 12000);
      expect(purchases.single.grams, 2);
      expect(purchases.single.karat, 21);
      expect(purchases.single.photoPath, isNotNull);
      expect(File(purchases.single.photoPath!).existsSync(), isTrue);

      final List<GoldHolding> gold =
          await tester.runAsync(() => store.gold()) ?? <GoldHolding>[];
      expect(gold.length, 1);
      expect(gold.single.grams, 2);
      expect(gold.single.karat, 21);
      await pumpUntilFound(
        tester,
        find.byKey(Key('invoice-row-${purchases.single.id}')),
      );
    });

    testWidgets('من غير صورة كمان بتتحفظ: الصورة اختيارية مش شرط', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.625;
      addTearDown(tester.view.reset);

      final WealthStore store = WealthStore();
      final DateTime now = DateTime(2026, 12, 17, 12);
      await tester.runAsync(() async {
        await store.saveGoldRate(6000, now: now);
      });
      await tester.pumpWidget(
        MaterialApp(
          theme: harnessTheme(Brightness.dark),
          home: GoldInvoicePage(store: store, now: () => now),
        ),
      );
      await pumpUntilFound(tester, find.byKey(const Key('invoice-save')));

      await tester.enterText(find.byKey(const Key('invoice-amount')), '10500');
      await tester.enterText(find.byKey(const Key('invoice-grams')), '2');
      await tester.tap(find.byKey(const Key('invoice-karat-21')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('invoice-save')));
      await pumpUntilTrue(
        tester,
        () async => (await store.purchases()).isNotEmpty,
        reason: 'الفاتورة ماتحفظتش',
      );

      expect(find.byKey(const Key('invoice-issues-dialog')), findsNothing);
      final List<GoldPurchase> purchases =
          await tester.runAsync(() => store.purchases()) ?? <GoldPurchase>[];
      expect(purchases.length, 1);
      expect(purchases.single.photoPath, isNull);
    });
  });
}
