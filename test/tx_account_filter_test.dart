// تصفية المعاملات بالحساب.
//
// اللي بيتحاسب: الشيت فيها «الحساب» بأسماء الحسابات المربوطة، اختيار حساب
// بيقصّ القايمة على معاملاته هو بس، «الكل» بيرجّعها، والحساب بيدخل في وصف
// التصفية اللي بيتكتب على الزرار.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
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

/// قايمة الرئيسية بتبني الصفوف اللي على الشاشة بس، وقسم المعاملات تحت
/// المحفظة والحسابات. فبننزل له قبل ما نتأكد من الصفوف.
Future<void> _scrollToTransactions(WidgetTester tester) async {
  // الرئيسية قايمة بتبني اللي حوالين الشاشة بس، وسحب بعدد محسوب بقى بيتوقف
  // على طول اللي فوق المعاملات — والبلوك الجديد في أول الشاشة غيّره. بنسحب
  // لحد ما الهدف يبان فعلًا، مش لحد ما يتبني.
  await tester.scrollUntilVisible(
    find.byKey(const Key('tx-filter-button')),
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

/// زرار التصفية قاعد تحت «أحدث المعاملات»، وممكن يقع تحت شريط التبويبات لما
/// ارتفاع الشاشة يختلف (الخطوط على CI مش نفسها اللي على الجهاز اللي كتب
/// الاختبار)، فالدوس على مكانه بيصيب الشريط مش الزرار. بنجيبه في الشاشة الأول.
Future<void> _tapFilter(WidgetTester tester, Key key) async {
  final Finder button = find.byKey(key);
  // الزرار تحت المعاملات، ومش بيتبني غير لما يقرّب من الشاشة. الأول بننزل
  // له، وبعدين بنجيبه في الشاشة — نفس اللي المستخدم بيعمله.
  if (button.evaluate().isEmpty) await _scrollToTransactions(tester);
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pumpAndSettle();
}

/// الشيبس بتتحرك أفقي في صف طويل، فالشيب اللي بره الشاشة لازم يتزحلق له
/// الأول — نفس اللي المستخدم بيعمله بصبعه.
Future<void> _tapChip(WidgetTester tester, Key key) async {
  final Finder chip = find.byKey(key);
  await tester.ensureVisible(chip);
  await tester.pumpAndSettle();
  await tester.tap(chip);
  await tester.pumpAndSettle();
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

  testWidgets('اختيار حساب بيقصّ القايمة على معاملاته هو بس', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    final db = app.DatabaseService.instance;
    await tester.runAsync(() async {
      await db.clearAllForTesting();
      await db.addAccount(
        bankName: 'البنك التجاري الدولي - CIB',
        accountType: 'credit_card',
        last4: '6520',
        initialBalance: 47700,
      );
      await db.addAccount(
        bankName: 'البنك الأهلي المصري - NBE',
        accountType: 'debit_card',
        last4: '4512',
        initialBalance: 33450,
      );
      final DateTime at = DateTime(2026, 12, 10, 18, 20);
      await db.importSms(
        'CIB',
        'Your Credit Card ending with 6520 was used for EGP 1,240.50 at '
            'CARREFOUR EGYPT on 10-DEC-2026 18:20. Available credit limit is EGP 48,759.50.',
        receivedAt: at,
      );
      await db.importSms(
        'CIB',
        'Purchase of EGP 350.00 on card ***6520 at TALABAT EGYPT on '
            '10/12/2026 21:05. Avl Bal: EGP 11,010.00.',
        receivedAt: at.add(const Duration(hours: 2)),
      );
      await db.importSms(
        'NBE',
        'تم خصم مبلغ 800.00 جم من حسابك ***4512 لدى AMAZON.EG بتاريخ '
            '10/12/2026. رصيدك المتاح 32,650.00 جم.',
        receivedAt: at.add(const Duration(hours: 3)),
      );
    });

    await tester.pumpWidget(const app.SmartBankTrackerApp());
    await _settle(tester, frames: 8);

    // التلاتة ظاهرين قبل أي تصفية.
    await _scrollToTransactions(tester);
    expect(find.textContaining('CARREFOUR'), findsOneWidget);
    expect(find.textContaining('TALABAT'), findsOneWidget);
    expect(find.textContaining('AMAZON'), findsOneWidget);

    await _tapFilter(tester, const Key('tx-filter-button'));
    expect(find.text('الحساب'), findsOneWidget);

    final int cibId =
        (await tester.runAsync(() => db.getAccounts()))!.firstWhere(
              (Map<String, dynamic> a) => a['last4'] == '6520',
            )['id']
            as int;
    await _tapChip(tester, Key('tx-account-$cibId'));
    await tester.tap(find.text('تمام'));
    // القايمة بتتقري من القاعدة بعد اختيار الشيب، فمحتاجة وقت حقيقي مش
    // pumpAndSettle بس.
    await _settle(tester, frames: 4);

    await _scrollToTransactions(tester);
    expect(find.textContaining('CARREFOUR'), findsOneWidget);
    expect(find.textContaining('TALABAT'), findsOneWidget);
    expect(
      find.textContaining('AMAZON'),
      findsNothing,
      reason: 'معاملة الحساب التاني ما تظهرش',
    );
    // الحساب بيدخل في وصف التصفية.
    expect(find.textContaining('6520'), findsWidgets);

    // «الكل» بترجّع القايمة زي ما كانت.
    await _tapFilter(tester, const Key('tx-filter-button'));
    await _tapChip(tester, const Key('tx-account-all'));
    await tester.tap(find.text('تمام'));
    // القايمة بتتقري من القاعدة بعد اختيار الشيب، فمحتاجة وقت حقيقي مش
    // pumpAndSettle بس.
    await _settle(tester, frames: 4);

    await _scrollToTransactions(tester);
    expect(find.textContaining('AMAZON'), findsOneWidget);
    expect(find.textContaining('CARREFOUR'), findsOneWidget);
  });

  testWidgets('مسح التصفية بيرجّع «الكل» كمان', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    final db = app.DatabaseService.instance;
    late int cibId;
    await tester.runAsync(() async {
      await db.clearAllForTesting();
      await db.addAccount(
        bankName: 'البنك التجاري الدولي - CIB',
        accountType: 'credit_card',
        last4: '6520',
        initialBalance: 47700,
      );
      await db.addAccount(
        bankName: 'البنك الأهلي المصري - NBE',
        accountType: 'debit_card',
        last4: '4512',
        initialBalance: 33450,
      );
      await db.importSms(
        'CIB',
        'Your Credit Card ending with 6520 was used for EGP 1,240.50 at '
            'CARREFOUR EGYPT on 10-DEC-2026 18:20.',
        receivedAt: DateTime(2026, 12, 10, 18, 20),
      );
      await db.importSms(
        'NBE',
        'تم خصم مبلغ 800.00 جم من حسابك ***4512 لدى AMAZON.EG بتاريخ 10/12/2026.',
        receivedAt: DateTime(2026, 12, 10, 21, 0),
      );
      cibId =
          ((await db.getAccounts()).firstWhere(
                (Map<String, dynamic> a) => a['last4'] == '6520',
              )['id'])
              as int;
    });

    await tester.pumpWidget(const app.SmartBankTrackerApp());
    await _settle(tester, frames: 8);

    // الكارت الائتماني بقى بيحمل سطر «حدد الحد الائتماني» فوقه، فزرار
    // التصفية نزل تحت والقايمة بتبني اللي على الشاشة بس. بننزل للمعاملات
    // الأول زي ما المستخدم بيعمل، زي ما أول اختبار بيعمل.
    await _scrollToTransactions(tester);
    await _tapFilter(tester, const Key('tx-filter-button'));
    await _tapChip(tester, Key('tx-account-$cibId'));
    await tester.tap(find.text('تمام'));
    // القايمة بتتقري من القاعدة بعد اختيار الشيب، فمحتاجة وقت حقيقي مش
    // pumpAndSettle بس.
    await _settle(tester, frames: 4);
    await _scrollToTransactions(tester);
    expect(find.textContaining('AMAZON'), findsNothing);

    // زرار المسح × جنب الوصف.
    await _tapFilter(tester, const Key('tx-filter-clear'));
    await _settle(tester, frames: 4);
    await _scrollToTransactions(tester);
    expect(find.textContaining('AMAZON'), findsOneWidget);
    // السنيك بار بيسيب مؤقت شغّال، والاختبار لازم يخليه يخلص.
    await tester.pump(const Duration(seconds: 5));
    await _settle(tester, frames: 2);
  });

  testWidgets('«من غير حساب» بيسيب اللي مش على حساب بس', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    final db = app.DatabaseService.instance;
    late int cibId;
    await tester.runAsync(() async {
      await db.clearAllForTesting();
      await db.addAccount(
        bankName: 'البنك التجاري الدولي - CIB',
        accountType: 'credit_card',
        last4: '6520',
        initialBalance: 47700,
      );
      await db.importSms(
        'CIB',
        'Your Credit Card ending with 6520 was used for EGP 1,240.50 at '
            'CARREFOUR EGYPT on 10-DEC-2026 18:20.',
        receivedAt: DateTime(2026, 12, 10, 18, 20),
      );
      // مرسل مالوش حساب عند المستخدم، فالمعاملة بتتسجل من غير حساب.
      await db.importSms(
        'QNB',
        'Purchase of EGP 120.00 on card ***9999 at UBER EGYPT on '
            '10/12/2026 22:10.',
        receivedAt: DateTime(2026, 12, 10, 22, 10),
      );
      cibId =
          ((await db.getAccounts()).firstWhere(
                (Map<String, dynamic> a) => a['last4'] == '6520',
              )['id'])
              as int;
    });

    await tester.pumpWidget(const app.SmartBankTrackerApp());
    await _settle(tester, frames: 8);

    await _tapFilter(tester, const Key('tx-filter-button'));
    expect(find.byKey(const Key('tx-account-unlinked')), findsOneWidget);
    await _tapChip(tester, const Key('tx-account-unlinked'));
    await tester.tap(find.text('تمام'));
    // القايمة بتتقري من القاعدة بعد اختيار الشيب، فمحتاجة وقت حقيقي مش
    // pumpAndSettle بس.
    await _settle(tester, frames: 4);

    await _scrollToTransactions(tester);
    expect(
      find.textContaining('UBER'),
      findsOneWidget,
      reason: 'المعاملة اللي من غير حساب هي اللي بتفضل',
    );
    expect(
      find.textContaining('CARREFOUR'),
      findsNothing,
      reason: 'المعاملة اللي على حساب بتخرج من الشاشة',
    );

    // اختيار حساب بعدها بيلغي «من غير حساب» بدل ما يختار الاتنين.
    await _tapFilter(tester, const Key('tx-filter-button'));
    await _tapChip(tester, Key('tx-account-$cibId'));
    await tester.tap(find.text('تمام'));
    // القايمة بتتقري من القاعدة بعد اختيار الشيب، فمحتاجة وقت حقيقي مش
    // pumpAndSettle بس.
    await _settle(tester, frames: 4);

    await _scrollToTransactions(tester);
    expect(find.textContaining('CARREFOUR'), findsOneWidget);
    expect(find.textContaining('UBER'), findsNothing);
  });
}
