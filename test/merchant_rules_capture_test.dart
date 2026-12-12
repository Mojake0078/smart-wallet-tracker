// لقطات قواعد التصنيف: الورقة وهي بتقول إن التصنيف جه من قاعدة، وشاشة
// القواعد نفسها.
//
// الأسماء: shots/tx-rule-note-dark.png و shots/merchant-rules-dark.png.
import 'dart:io';
import 'dart:typed_data';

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

Future<void> _loadFont(String path, String family) async {
  final bytes = File(path).readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(
        Future<ByteData>.value(ByteData.view(Uint8List.fromList(bytes).buffer)));
  await loader.load();
}

void _drain(WidgetTester tester) => drainPlatformExceptions(tester);

Future<void> _settle(WidgetTester tester, {int frames = 6}) async {
  for (var i = 0; i < frames; i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pump(const Duration(milliseconds: 150));
    _drain(tester);
  }
}

Future<void> _scrollToTransactions(WidgetTester tester) async {
  final Finder homeList = find.byType(ListView).first;
  for (var i = 0; i < 4; i++) {
    await tester.drag(homeList, const Offset(0, -260));
    await tester.pump(const Duration(milliseconds: 200));
    if (find.textContaining('CARREFOUR').evaluate().isNotEmpty) return;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  setUpAll(() async {
    await loadAlexandria();
    final String flutterRoot = Platform.environment['FLUTTER_ROOT'] ??
        '${Platform.environment['HOME']}/flutter';
    final String materialFonts =
        '$flutterRoot/bin/cache/artifacts/material_fonts';
    await _loadFont(
        '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf', 'Roboto');
    await _loadFont(
        '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', 'Roboto');
    await _loadFont('$materialFonts/MaterialIcons-Regular.otf', 'MaterialIcons');
    for (final String name in _mockedChannels) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
              MethodChannel(name), (MethodCall call) async => null);
    }
  });

  testWidgets('capture the rule note and the rules screen',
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
          initialBalance: 50000);
      await db.addAccount(
          bankName: 'NBE',
          accountType: 'debit_card',
          last4: '4512',
          initialBalance: 33450);
      // قاعدتين اتعلموا من تعديلات سابقة.
      await db.learnMerchantRule(merchant: 'CARREFOUR EGYPT', category: 'food');
      await db.learnMerchantRule(merchant: 'TALABAT EGYPT', category: 'restaurants');
      await db.importSms(
          'CIB',
          'Your Credit Card ending with 6520 was used for EGP 1,240.50 at '
          'CARREFOUR EGYPT on 10-DEC-2026 18:20. Available credit limit is EGP 48,759.50.',
          receivedAt: DateTime(2026, 12, 10, 18, 20));
      await db.importSms(
          'CIB',
          'Purchase of EGP 350.00 on card ***6520 at TALABAT EGYPT on '
          '10/12/2026 21:05. Avl Bal: EGP 11,010.00.',
          receivedAt: DateTime(2026, 12, 10, 21, 5));
    });

    await tester.pumpWidget(const app.SmartBankTrackerApp());
    await _settle(tester, frames: 8);
    await _scrollToTransactions(tester);

    await tester.tap(find.textContaining('CARREFOUR'));
    await tester.pumpAndSettle();
    await _settle(tester, frames: 3);
    await captureShot(tester, 'shots/tx-rule-note-dark.png');

    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();

  });

  testWidgets('capture the rules screen', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    final List<MerchantRule> rules = <MerchantRule>[
      MerchantRule(
        id: 2,
        key: 'TALABAT EGYPT',
        category: 'restaurants',
        createdAt: DateTime(2026, 12, 12),
        updatedAt: DateTime(2026, 12, 12),
      ),
      MerchantRule(
        id: 1,
        key: 'كارفور',
        category: 'food',
        createdAt: DateTime(2026, 12, 11),
        updatedAt: DateTime(2026, 12, 11),
      ),
    ];
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      theme: ThemeData(
        brightness: Brightness.dark,
        fontFamily: 'Alexandria',
        scaffoldBackgroundColor: const Color(0xFF0B1315),
        cardColor: const Color(0xFF132024),
        primaryColor: const Color(0xFF10B981),
      ).copyWith(
        textTheme: ThemeData(brightness: Brightness.dark)
            .textTheme
            .apply(fontFamily: 'Alexandria', fontFamilyFallback: <String>['Roboto']),
      ),
      home: MerchantRulesPage(
        load: () async => rules,
        remove: (String key) async {},
      ),
    ));
    await _settle(tester, frames: 4);
    await captureShot(tester, 'shots/merchant-rules-dark.png');
  });
}
