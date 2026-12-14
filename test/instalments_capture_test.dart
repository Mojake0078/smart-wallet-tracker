// لقطات شاشات الأقساط الأربعة، بنفس أرقام المواصفة عشان تتقارن بالمرسوم.
//
// البيانات هنا ثابتة ومش من القاعدة: الشاشات بتاخد كل حاجة كـparameter،
// فاللقطة بتتقارن بالصورة المرجعية من غير قاعدة ولا رسالة بنك.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/instalments.dart';
import 'package:smart_bank_tracker_egypt/instalments_page.dart';

import 'shot_helper.dart';

final DateTime _now = DateTime(2026, 12, 13);

List<InstalmentPlan> _plans() => <InstalmentPlan>[
      InstalmentPlan(
        id: 1,
        providerName: 'فاليو — أجهزة منزلية',
        providerMark: 'V',
        monthlyAmount: 1250,
        instalmentCount: 18,
        paidCount: 7,
        startDate: DateTime(2026, 5, 15),
        purchasePrice: 22500,
        downPayment: 2500,
        colorIndex: 0,
      ),
      InstalmentPlan(
        id: 2,
        providerName: 'CIB — تقسيط مشتريات',
        providerMark: 'CIB',
        monthlyAmount: 1600,
        instalmentCount: 12,
        paidCount: 4,
        startDate: DateTime(2026, 8, 20),
        purchasePrice: 19200,
        colorIndex: 1,
      ),
      InstalmentPlan(
        id: 3,
        providerName: 'Sympl — ملابس',
        providerMark: 'S',
        monthlyAmount: 1600,
        instalmentCount: 9,
        paidCount: 2,
        startDate: DateTime(2026, 10, 25),
        purchasePrice: 14400,
        colorIndex: 2,
      ),
    ];

final List<InstSubscription> _subs = <InstSubscription>[
  InstSubscription(
      id: 1,
      name: 'نتفليكس',
      mark: 'نت',
      colorIndex: 0,
      amount: 165,
      billingDay: 12,
      enabled: true,
      nextCharge: DateTime(2026, 12, 12)),
  InstSubscription(
      id: 2,
      name: 'سبوتيفاي',
      mark: 'سب',
      colorIndex: 1,
      amount: 79,
      billingDay: 18,
      enabled: true,
      nextCharge: DateTime(2026, 12, 18)),
  InstSubscription(
      id: 3,
      name: 'النادي — جولدز جيم',
      mark: 'الن',
      colorIndex: 2,
      amount: 450,
      billingDay: 1,
      enabled: true,
      nextCharge: DateTime(2027, 1, 1)),
  InstSubscription(
      id: 4,
      name: 'iCloud+ 200GB',
      mark: 'iC',
      colorIndex: 0,
      amount: 100,
      billingDay: 5,
      enabled: false,
      nextCharge: DateTime(2027, 1, 5)),
];

Widget _page(int tab) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(),
      home: InstalmentsPage(
        plans: _plans(),
        subscriptions: _subs,
        initialTab: tab,
        now: _now,
        pendingMessage: 'رسالة من CIB: قسط فاليو 1,250 ج.م — ضيفه للخطة؟',
        onReload: () async => _plans(),
        onRecordPayment: (int id) async => true,
        onSetPlanReminder: (int id, bool enabled) async {},
        onSetSubscriptionEnabled: (int id, bool enabled) async {},
        onAddPlan: (NewPlanRequest request) async {},
        loadPayments: (int id) async => <Map<String, dynamic>>[],
      ),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await loadAlexandria();
    final String flutterRoot = Platform.environment['FLUTTER_ROOT'] ??
        '${Platform.environment['HOME']}/flutter';
    for (final String path in <String>[
      '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',
      '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',
    ]) {
      final Uint8List bytes = File(path).readAsBytesSync();
      final FontLoader loader = FontLoader('Roboto')
        ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
      await loader.load();
    }
    final Uint8List icons = File(
            '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf')
        .readAsBytesSync();
    final FontLoader iconLoader = FontLoader('MaterialIcons')
      ..addFont(Future<ByteData>.value(ByteData.view(icons.buffer)));
    await iconLoader.load();
  });

  Future<void> shot(WidgetTester tester, String path) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    await captureShot(tester, path);
  }

  testWidgets('أقساط tab', (WidgetTester tester) async {
    await tester.pumpWidget(_page(0));
    await shot(tester, 'shots/inst-01-aqsat.png');
  });

  testWidgets('اشتراكات tab', (WidgetTester tester) async {
    await tester.pumpWidget(_page(1));
    await shot(tester, 'shots/inst-02-subs.png');
  });

  testWidgets('plan detail', (WidgetTester tester) async {
    final List<Map<String, dynamic>> payments = <Map<String, dynamic>>[
      for (int i = 1; i <= 7; i++)
        <String, dynamic>{
          'instalment_index': i,
          'paid_at': addMonths(DateTime(2026, 5, 15), i - 1).toIso8601String(),
          'amount': 1250.0,
        },
    ];
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(),
      home: PlanDetailPage(
        plan: _plans().first,
        loadPayments: (int id) async => payments,
        onRecordPayment: (int id) async => true,
        onSetReminder: (int id, bool enabled) async {},
      ),
    ));
    await shot(tester, 'shots/inst-03-detail.png');
  });

  testWidgets('add plan', (WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(),
      home: AddPlanPage(
        providers: const <String>['CIB — بطاقة ائتمان', 'NBE — بطاقة خصم'],
        onSave: (NewPlanRequest request) async {},
        // تاريخ ثابت: الشاشة بتبدأ من «النهاردة»، واللقطة المرجعية كانت
        // بتتغيّر كل نص الليل لما التاريخ الحقيقي بيتغيّر.
        today: DateTime(2026, 12, 13),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.enterText(find.byKey(const Key('inst-add-amount')), '1875');
    await tester.pump(const Duration(milliseconds: 100));
    await shot(tester, 'shots/inst-04-add-plan.png');
  });

  // طريقة «المبلغ والفائدة»: ١٠,٠٠٠ على ١٢٪ لمدة ١٢ شهر — الفايدة والإجمالي
  // والقسط وآخر قسط اللي بياخد فرق القرش، كلهم ظاهرين قبل الحفظ.
  testWidgets('add plan, financed', (WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(),
      home: AddPlanPage(
        providers: const <String>['CIB — بطاقة ائتمان', 'NBE — بطاقة خصم'],
        onSave: (NewPlanRequest request) async {},
        // تاريخ ثابت: الشاشة بتبدأ من «النهاردة»، واللقطة المرجعية كانت
        // بتتغيّر كل نص الليل لما التاريخ الحقيقي بيتغيّر.
        today: DateTime(2026, 12, 13),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.byKey(const Key('inst-mode-financed')));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.enterText(find.byKey(const Key('inst-add-amount')), '10000');
    await tester.enterText(find.byKey(const Key('inst-add-rate')), '12');
    await tester.pump(const Duration(milliseconds: 100));
    await shot(tester, 'shots/inst-06-add-plan-financed.png');
  });

  testWidgets('home entry card', (WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          backgroundColor: InstTokens.bg,
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: InstalmentsHomeCard(
              plans: _plans(),
              onTap: () {},
            ),
          ),
        ),
      ),
    ));
    await shot(tester, 'shots/inst-05-home-card.png');
  });
}
