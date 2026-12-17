// لقطات تصفية الحساب: الشيت مفتوح وحساب متحدد، والقايمة بعد التصفية.
//
// الأسماء: shots/tx-filter-account-dark.png، tx-filter-account-light.png،
// tx-list-account-dark.png، tx-list-account-light.png.
import 'dart:io';
import 'dart:typed_data';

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

Future<void> _tapFilter(WidgetTester tester) async {
  final Finder button = find.byKey(const Key('tx-filter-button'));
  // القايمة بتبني اللي حوالين الشاشة بس، والزرار تحت البلوك الجديد في أول
  // الرئيسية. بننزل له الأول — نفس اللي المستخدم بيعمله — وبعدين بندوس.
  await tester.scrollUntilVisible(
    button,
    240,
    scrollable: find
        .descendant(
            of: find.byType(ListView).first,
            matching: find.byType(Scrollable))
        .first,
  );
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pumpAndSettle();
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

  testWidgets('capture the account filter sheet and the filtered list',
      (WidgetTester tester) async {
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
          initialBalance: 47700);
      await db.addAccount(
          bankName: 'البنك الأهلي المصري - NBE',
          accountType: 'debit_card',
          last4: '4512',
          initialBalance: 33450);
      await db.addAccount(
          bankName: 'بنك مصر - Banque Misr',
          accountType: 'debit_card',
          last4: '3091',
          initialBalance: 14200);
      final DateTime at = DateTime(2026, 12, 10, 18, 20);
      await db.importSms(
          'CIB',
          'Your Credit Card ending with 6520 was used for EGP 1,240.50 at '
          'CARREFOUR EGYPT on 10-DEC-2026 18:20. Available credit limit is EGP 48,759.50.',
          receivedAt: at);
      await db.importSms(
          'CIB',
          'Purchase of EGP 350.00 on card ***6520 at TALABAT EGYPT on '
          '10/12/2026 21:05. Avl Bal: EGP 11,010.00.',
          receivedAt: at.add(const Duration(hours: 2)));
      await db.importSms(
          'NBE',
          'تم خصم مبلغ 800.00 جم من حسابك ***4512 لدى AMAZON.EG بتاريخ '
          '10/12/2026. رصيدك المتاح 32,650.00 جم.',
          receivedAt: at.add(const Duration(hours: 3)));
      await db.importSms(
          'BM',
          'تم خصم مبلغ 640.00 جنيه مصري من حسابك ***3091 سداد فاتورة كهرباء '
          'جنوب القاهرة بتاريخ 10/12/2026. رصيدك المتاح 13,560.00 جنيه مصري.',
          receivedAt: at.add(const Duration(hours: 4)));
      cibId = ((await db.getAccounts())
          .firstWhere((Map<String, dynamic> a) => a['last4'] == '6520')['id']) as int;
    });

    await tester.pumpWidget(const app.SmartBankTrackerApp());
    await _settle(tester, frames: 8);

    await _tapFilter(tester);
    await tester.tap(find.byKey(Key('tx-account-$cibId')));
    await tester.pumpAndSettle();
    await captureShot(tester, 'shots/tx-filter-account-dark.png');

    await tester.tap(find.text('تم'));
    await tester.pumpAndSettle();
    await _scrollToTransactions(tester);
    await _settle(tester, frames: 3);
    await captureShot(tester, 'shots/tx-list-account-dark.png');

    await tester.tap(find.byTooltip('تبديل الوضع الليلي والنهاري').first);
    await _settle(tester, frames: 8);
    await _scrollToTransactions(tester);
    await captureShot(tester, 'shots/tx-list-account-light.png');

    await _tapFilter(tester);
    await tester.tap(find.byKey(Key('tx-account-$cibId')));
    await tester.pumpAndSettle();
    await captureShot(tester, 'shots/tx-filter-account-light.png');
  });

  testWidgets('capture the unlinked-only filter and its list',
      (WidgetTester tester) async {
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
          initialBalance: 47700);
      await db.addAccount(
          bankName: 'البنك الأهلي المصري - NBE',
          accountType: 'debit_card',
          last4: '4512',
          initialBalance: 33450);
      final DateTime at = DateTime(2026, 12, 10, 18, 20);
      await db.importSms(
          'CIB',
          'Your Credit Card ending with 6520 was used for EGP 1,240.50 at '
          'CARREFOUR EGYPT on 10-DEC-2026 18:20. Available credit limit is EGP 48,759.50.',
          receivedAt: at);
      await db.importSms(
          'NBE',
          'تم خصم مبلغ 800.00 جم من حسابك ***4512 لدى AMAZON.EG بتاريخ '
          '10/12/2026. رصيدك المتاح 32,650.00 جم.',
          receivedAt: at.add(const Duration(hours: 3)));
      // مرسل مالوش حساب عند المستخدم: المعاملة بتتسجل من غير حساب.
      await db.importSms(
          'QNB',
          'Purchase of EGP 120.00 on card ***9999 at UBER EGYPT on '
          '10/12/2026 22:10.',
          receivedAt: at.add(const Duration(hours: 4)));
    });

    await tester.pumpWidget(const app.SmartBankTrackerApp());
    await _settle(tester, frames: 8);

    await _tapFilter(tester);
    final Finder unlinked = find.byKey(const Key('tx-account-unlinked'));
    await tester.ensureVisible(unlinked);
    await tester.pumpAndSettle();
    await tester.tap(unlinked);
    await tester.pumpAndSettle();
    await captureShot(tester, 'shots/tx-filter-unlinked-dark.png');

    await tester.tap(find.text('تم'));
    await tester.pumpAndSettle();
    await _scrollToTransactions(tester);
    await _settle(tester, frames: 3);
    await captureShot(tester, 'shots/tx-list-unlinked-dark.png');
  });
}
