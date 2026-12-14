// لقطات الأدوات التلاتة في الثيمين، من التطبيق الحقيقي.
//
// الاختبار ده مابيقارنش بصور مرجعية: بيكتب الصور في المجلد اللي في
// ANALYTICS_TOOLS_SHOTS، ولو المتغيّر مش متحدد بيمشي من غير ما يعمل حاجة.
// السبب: اللقطات دي للعرض والمراجعة، ومقارنة بكسل على جهاز مختلف بتفشل من
// غير ما يكون في التطبيق عيب.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:smart_bank_tracker_egypt/app_icons.dart';
import 'package:smart_bank_tracker_egypt/subscriptions.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'shot_helper.dart';
import 'db_isolation.dart';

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

Future<void> _loadFont(String path, String family) async {
  final bytes = File(path).readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(
        Future<ByteData>.value(ByteData.view(Uint8List.fromList(bytes).buffer)));
  await loader.load();
}

void _drain(WidgetTester tester) => drainPlatformExceptions(tester);

Future<void> _settle(WidgetTester tester, {int frames = 14}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 150));
    _drain(tester);
  }
}

Future<void> _shot(WidgetTester tester, String dir, String name) async {
  final File file = File('$dir/$name.png');
  file.parent.createSync(recursive: true);
  final bool previous = autoUpdateGoldenFiles;
  autoUpdateGoldenFiles = true;
  try {
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile(Uri.file(file.path)));
  } finally {
    autoUpdateGoldenFiles = previous;
  }
}

/// ينزل لحد ما الصف المطلوب يبان، لأن التحليلات أطول من الشاشة.
Future<void> _scrollTo(WidgetTester tester, Finder target) async {
  for (var i = 0; i < 6; i++) {
    if (tester.any(target)) {
      await tester.ensureVisible(target);
      await _settle(tester, frames: 4);
      return;
    }
    await tester.drag(find.byType(ListView).last, const Offset(0, -300));
    await _settle(tester, frames: 6);
  }
  fail('الصف مش ظاهر بعد التمرير');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  setUpAll(isolateTestDatabases);

  setUpAll(() async {
    await app.DatabaseService.useInMemoryDatabaseForTesting();
    for (final String name in _mockedChannels) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
              MethodChannel(name), (MethodCall call) async => null);
    }
    final String flutterRoot = Platform.environment['FLUTTER_ROOT'] ??
        '${Platform.environment['HOME']}/flutter';
    await _loadFont(
        '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf', 'Roboto');
    await _loadFont(
        '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', 'Roboto');
    await _loadFont(
        '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
        'MaterialIcons');
  });

  testWidgets('لقطات الالتزامات والرصيد في الثيمين',
      (WidgetTester tester) async {
    final String? dir = Platform.environment['ANALYTICS_TOOLS_SHOTS'];
    if (dir == null) return;

    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    await loadAlexandria();

    final db = app.DatabaseService.instance;
    await tester.runAsync(() async {
      await db.clearAllForTesting();
      await db.addAccount(
          bankName: 'البنك التجاري الدولي - CIB',
          accountType: 'credit_card',
          last4: '6520',
          initialBalance: 24000);
      await db.addAccount(
          bankName: 'البنك الأهلي المصري - NBE',
          accountType: 'debit_card',
          last4: '4512',
          initialBalance: 18270);
      for (final List<String> m in <List<String>>[
        <String>[
          'CIB',
          'Your Credit Card ending with 6520 was used for EGP 1,240.50 at CARREFOUR on 10-DEC-2026 18:20. Available credit limit is EGP 22,759.00.'
        ],
        <String>[
          'CIB',
          'Your Credit Card ending with 6520 was used for EGP 640.00 at UBER TRIP on 09-DEC-2026 08:10. Available credit limit is EGP 22,119.00.'
        ],
        <String>[
          'NBE',
          'تم خصم مبلغ 180.00 جم من حسابك رقم ***4512 بتاريخ 08/12/2026 مقابل فاتورة كهرباء. رصيدك المتاح 18,090.00 جم.'
        ],
        <String>[
          'NBE',
          'تم خصم مبلغ 320.00 جم من حسابك رقم ***4512 بتاريخ 05/12/2026 مقابل مشتريات. رصيدك المتاح 17,770.00 جم.'
        ],
      ]) {
        await db.processIncomingSms(m[0], m[1]);
      }
      // خطة قسط بدأت في مايو ودفعت ٦ أقساط: القسط الجاي فات معاده، واللي بعده
      // في المدى — عشان حالة «متأخر» تبان في اللقطة.
      await db.addInstalmentPlan(
        providerName: 'فاليو — أيفون 15',
        providerMark: 'V',
        monthlyAmount: 1250,
        instalmentCount: 18,
        startDate: DateTime(2026, 5, 20),
        purchasePrice: 22500,
      );
      for (var i = 0; i < 6; i++) {
        await db.recordInstalmentPayment(1);
      }
      await db.addInstalmentPlan(
        providerName: 'سهولة — غسالة',
        providerMark: 'S',
        monthlyAmount: 800,
        instalmentCount: 12,
        startDate: DateTime(2026, 12, 28),
        purchasePrice: 9600,
      );
      await db.saveSubscription(SubscriptionSuggestion(
        merchantKey: 'netflix',
        label: 'NETFLIX',
        amount: 250,
        occurrences: 4,
        lastChargedAt: DateTime(2026, 11, 18),
        nextExpectedAt: DateTime(2026, 12, 18),
      ));
      await db.saveSubscription(SubscriptionSuggestion(
        merchantKey: 'spotify',
        label: 'SPOTIFY',
        amount: 149,
        occurrences: 5,
        lastChargedAt: DateTime(2026, 12, 2),
        nextExpectedAt: DateTime(2027, 1, 2),
      ));
    });

    await tester.pumpWidget(const app.SmartBankTrackerApp());
    for (var i = 0; i < 6; i++) {
      await tester
          .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
      await _settle(tester, frames: 4);
    }

    await tester.tap(find.text('التحليلات').last);
    await _settle(tester, frames: 4);
    await pumpRealTime(tester);
    await _settle(tester, frames: 10);

    Future<void> captureAll(String theme) async {
      await _scrollTo(tester, find.byKey(const Key('commitments-section')));
      await _shot(tester, dir, 'section-$theme');

      await tester.tap(find.byKey(const Key('open-bills')));
      await _settle(tester, frames: 10);
      await _shot(tester, dir, 'bills-$theme');
      await tester.binding.handlePopRoute();
      await _settle(tester, frames: 10);

      await _scrollTo(tester, find.byKey(const Key('open-forecast')));
      await tester.tap(find.byKey(const Key('open-forecast')));
      await _settle(tester, frames: 10);
      await _shot(tester, dir, 'forecast-$theme');
      await tester.binding.handlePopRoute();
      await _settle(tester, frames: 10);

      await _scrollTo(tester, find.byKey(const Key('open-calendar')));
      await tester.tap(find.byKey(const Key('open-calendar')));
      await _settle(tester, frames: 10);
      await _shot(tester, dir, 'calendar-$theme');
      await tester.binding.handlePopRoute();
      await _settle(tester, frames: 10);
    }

    await captureAll('dark');
    // زرار الثيم في شريط التطبيق، زي باقي لقطات التحليلات.
    await tester.tap(find.byIcon(AppIcons.sun).first);
    await _settle(tester, frames: 12);
    await tester.tap(find.text('التحليلات').last);
    await _settle(tester, frames: 6);
    await captureAll('light');
  });
}
