// القواعد من ناحية المستخدم: تغيير تصنيف في الورقة بيتعلّم قاعدة، الرسالة
// الجديدة بتتسجل بيها، والورقة بتقول إن التصنيف جه من قاعدة.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:smart_bank_tracker_egypt/merchant_rules.dart';
import 'package:smart_bank_tracker_egypt/merchant_rules_page.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_isolation.dart';
import 'shot_helper.dart';

const List<String> _mockedChannels = <String>[
  'x-slayer/notifications_channel',
  'x-slayer/notifications_event',
  'flutter.baseflow.com/permissions/methods',
  'dev.fluttercommunity.plus/connectivity',
  'dev.fluttercommunity.plus/connectivity_status',
  'dev.fluttercommunity.plus/connectivity_plus',
  'flutter_sms_inbox',
  'smart_wallet/sms_inbox_events',
];

const String _carrefourSms =
    'Your Credit Card ending with 6520 was used for EGP 1,240.50 at '
    'CARREFOUR EGYPT on 10-DEC-2026 18:20. Available credit limit is EGP 48,759.50.';

void _drain(WidgetTester tester) => drainPlatformExceptions(tester);

Future<void> _settle(WidgetTester tester, {int frames = 6}) async {
  for (var i = 0; i < frames; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump(const Duration(milliseconds: 150));
    _drain(tester);
  }
}

Future<void> _scrollToTransactions(WidgetTester tester) async {
  // الرئيسية قايمة بتبني اللي حوالين الشاشة بس، وسحب بعدد محسوب بقى بيتوقف
  // على طول اللي فوق المعاملات — والبلوك الجديد في أول الشاشة غيّره. بنسحب
  // لحد ما الهدف يبان فعلًا، مش لحد ما يتبني.
  await tester.scrollUntilVisible(
    find.textContaining('CARREFOUR'),
    240,
    scrollable: find
        .descendant(
          of: find.byType(ListView).first,
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await tester.pump(const Duration(milliseconds: 200));
}

/// قراءات القاعدة بتمشي بعد الرسم على قاعدة حقيقية؛ بنسيبها تخلص قبل أي
/// استعلام جديد، وإلا sqflite بيسيب مؤقت ١٠ ثواني شغّال بعد ما الشجرة تتقفل.
Future<void> _settleDb(WidgetTester tester) => tester.runAsync(
  () => Future<void>.delayed(const Duration(milliseconds: 150)),
);

Future<void> _waitForCategorySave(WidgetTester tester) async {
  // The sheet offers Undo only after the write AND the dashboard refresh.
  // Waiting for animations, or reading the new rule, does not wait for both.
  final Finder saved = find.byKey(const Key('tx-undo'));
  final Stopwatch elapsed = Stopwatch()..start();
  while (saved.evaluate().isEmpty &&
      elapsed.elapsed < const Duration(seconds: 10)) {
    // Give the SQLite worker a real event-loop turn, then drain its callbacks
    // in the widget test's fake clock. No fixed delay or fake time advance.
    await tester.runAsync(() => Future<void>(() {}));
    await tester.pump();
  }
  expect(
    saved,
    findsOneWidget,
    reason: 'The category write and dashboard refresh must finish.',
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  setUpAll(() {
    for (final String name in _mockedChannels) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            MethodChannel(name),
            (MethodCall call) async => null,
          );
    }
  });

  testWidgets(
    'تغيير التصنيف في الورقة بيتعلم قاعدة، والرسالة اللي بعدها بتاخدها',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.625;
      addTearDown(tester.view.reset);

      final db = app.DatabaseService.instance;
      await tester.runAsync(() async {
        await db.clearAllForTesting();
        await db.addAccount(
          bankName: 'CIB',
          accountType: 'credit_card',
          last4: '6520',
          initialBalance: 50000,
        );
        await db.importSms(
          'CIB',
          _carrefourSms,
          receivedAt: DateTime(2026, 12, 10, 18, 20),
        );
      });

      await tester.pumpWidget(const app.SmartBankTrackerApp());
      // قراءات الفتح بتمشي على قاعدة حقيقية بعد الرسم؛ بنسيبها تخلص قبل
      // ما الاختبار يقفل الشجرة، وإلا sqflite بيسيب مؤقت ١٠ ثواني شغّال.
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)),
      );
      await _settle(tester, frames: 8);
      await _scrollToTransactions(tester);

      // افتح تفاصيل المعاملة وغيّر التصنيف من الورقة.
      await tester.tap(find.textContaining('CARREFOUR'));
      await tester.pumpAndSettle();
      await _settleDb(tester);
      expect(find.text('تفاصيل المعاملة'), findsOneWidget);

      await tester.tap(find.byKey(const Key('tx-category-row')));
      await tester.pumpAndSettle();
      await _settleDb(tester);
      // المنتقي قايمة طويلة، والتصنيف المطلوب مش أول الشاشة.
      await tester.scrollUntilVisible(
        find.byKey(const Key('tx-category-health')),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      await _settleDb(tester);
      await tester.tap(find.byKey(const Key('tx-category-health')));
      await tester.pumpAndSettle();
      await _waitForCategorySave(tester);

      // القاعدة اتكتبت من التعديل.
      final List<MerchantRule> rules = (await tester.runAsync(
        () => db.merchantRules(),
      ))!;
      expect(rules.single.key, 'كارفور');
      expect(rules.single.category, 'health');

      // الرسالة اللي بعدها من نفس المتجر بتتسجل بيها.
      final Map<String, dynamic> fresh = (await tester.runAsync(() async {
        await db.importSms(
          'CIB',
          _carrefourSms,
          receivedAt: DateTime(2026, 12, 11, 9, 30),
        );
        return (await db.getTransactions()).firstWhere(
          (Map<String, dynamic> t) => t['category_rule'] != null,
        );
      }))!;
      expect(
        fresh['category'],
        'health',
        reason: 'الرسالة الجديدة اتسجلت بالتصنيف المتعلّم',
      );
      expect(fresh['category_rule'], 'كارفور');
    },
  );

  testWidgets('الورقة بتقول إن التصنيف جه من قاعدة، ومسحها بيشيلها', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    final db = app.DatabaseService.instance;
    await tester.runAsync(() async {
      await db.clearAllForTesting();
      await db.addAccount(
        bankName: 'CIB',
        accountType: 'credit_card',
        last4: '6520',
        initialBalance: 50000,
      );
      await db.learnMerchantRule(
        merchant: 'CARREFOUR EGYPT',
        category: 'health',
      );
      await db.importSms(
        'CIB',
        _carrefourSms,
        receivedAt: DateTime(2026, 12, 10, 18, 20),
      );
    });

    await tester.pumpWidget(const app.SmartBankTrackerApp());
    // قراءات الفتح بتمشي على قاعدة حقيقية بعد الرسم؛ بنسيبها تخلص قبل
    // ما الاختبار يقفل الشجرة، وإلا sqflite بيسيب مؤقت ١٠ ثواني شغّال.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 150)),
    );
    await _settle(tester, frames: 8);
    await _scrollToTransactions(tester);
    await tester.tap(find.textContaining('CARREFOUR'));
    await tester.pumpAndSettle();
    await _settleDb(tester);

    expect(find.byKey(const Key('tx-category-rule-note')), findsOneWidget);
    expect(find.byKey(const Key('tx-category-rule-delete')), findsOneWidget);

    await tester.tap(find.byKey(const Key('tx-category-rule-delete')));
    await tester.pumpAndSettle();
    await _settleDb(tester);
    expect((await tester.runAsync(() => db.merchantRules()))!, isEmpty);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('شاشة القواعد: بتعرض اللي اتعلم وبتشيله', (
    WidgetTester tester,
  ) async {
    final List<MerchantRule> rules = <MerchantRule>[
      MerchantRule(
        id: 1,
        key: 'كارفور',
        category: 'health',
        createdAt: DateTime(2026, 12, 12),
        updatedAt: DateTime(2026, 12, 12),
      ),
      MerchantRule(
        id: 2,
        key: 'TALABAT EGYPT',
        category: 'food',
        createdAt: DateTime(2026, 12, 11),
        updatedAt: DateTime(2026, 12, 11),
      ),
    ];
    final List<String> removed = <String>[];

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        home: MerchantRulesPage(
          load: () async => rules
              .where((MerchantRule r) => !removed.contains(r.key))
              .toList(),
          remove: (String key) async => removed.add(key),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _settleDb(tester);

    expect(find.text('كارفور'), findsOneWidget);
    expect(find.text('TALABAT EGYPT'), findsOneWidget);
    expect(find.textContaining('بتتصنف «أكل»'), findsOneWidget);
    expect(find.textContaining('بتتصنف «صحة»'), findsOneWidget);

    await tester.tap(find.byKey(const Key('rule-delete-1')));
    await tester.pumpAndSettle();
    await _settleDb(tester);
    expect(removed, <String>['كارفور']);
    expect(find.text('كارفور'), findsNothing);
  });

  testWidgets('شاشة القواعد فاضية بتقول إزاي بتتعلم', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        home: MerchantRulesPage(
          load: () async => const <MerchantRule>[],
          remove: (String key) async {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _settleDb(tester);
    expect(find.textContaining('مفيش قواعد لسه'), findsOneWidget);
  });
}
