// لقطتين للحاجة اللي بتتغيّر من الإعدادات: قسم «الرئيسية» في الإعدادات،
// والرئيسية نفسها بعد ما الترتيب والستايل يتحفظوا.
//
// الترتيب المحفوظ بيتكتب في نفس مكان التخزين اللي الإعدادات بتكتب فيه
// (`app_meta`)، والتطبيق بيقراه في الفتح — يعني اللقطة بتثبت المسار كامل:
// حفظ ← قراءة عند الفتح ← عرض.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/home_layout.dart';
import 'package:smart_bank_tracker_egypt/home_ora.dart';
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
  'smart_wallet/sms_inbox',
];

void _drain(WidgetTester tester) => drainPlatformExceptions(tester);

Future<void> _loadFont(String path, String family) async {
  final Uint8List bytes = File(path).readAsBytesSync();
  final FontLoader loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

Future<void> _insertTx(
  app.DatabaseService db, {
  required String title,
  required String type,
  required double amount,
  required String category,
  required DateTime at,
  int? accountId,
  String sender = 'CIB',
}) async {
  final Database raw = await db.database;
  await raw.insert('transactions', <String, Object?>{
    'account_id': accountId,
    'title': title,
    'type': type,
    'amount': amount,
    'category': category,
    'raw_sms': 'رسالة تجريبية: $title',
    'source_sender': sender,
    'received_at': at.toIso8601String(),
    'dedupe_key': 'layout-$title-${at.toIso8601String()}',
    'created_at': at.toIso8601String(),
  });
}

Future<void> _seed(app.DatabaseService db) async {
  await db.clearAllForTesting();
  await db.addAccount(
      bankName: 'البنك التجاري الدولي - CIB',
      accountType: 'debit_card',
      last4: '5207',
      initialBalance: 24667);
  await db.addAccount(
      bankName: 'البنك الأهلي المصري - NBE',
      accountType: 'credit_card',
      last4: '4512',
      initialBalance: 33450);
  final List<Map<String, dynamic>> accounts = await db.getAccounts();
  int idOf(String last4) => accounts
      .firstWhere((Map<String, dynamic> a) => a['last4'] == last4)['id'] as int;

  final DateTime today = DateTime(2026, 12, 16, 9, 20);
  await _insertTx(db,
      title: 'TALABAT EGYPT',
      type: 'debit',
      amount: 185,
      category: 'restaurants',
      at: today,
      accountId: idOf('4512'));
  await _insertTx(db,
      title: 'UBER EGYPT',
      type: 'debit',
      amount: 62,
      category: 'transport',
      at: today.add(const Duration(hours: 2)),
      accountId: idOf('5207'));
  await _insertTx(db,
      title: 'CARREFOUR EGYPT',
      type: 'debit',
      amount: 1240.50,
      category: 'food',
      at: DateTime(2026, 12, 14, 14, 5),
      accountId: idOf('4512'));
  await _insertTx(db,
      title: 'راتب الشركة',
      type: 'credit',
      amount: 15000,
      category: 'salary',
      at: DateTime(2026, 12, 13, 16, 30),
      accountId: idOf('4512'),
      sender: 'NBE');
}

Future<void> _settle(WidgetTester tester, {int rounds = 6}) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 400)));
    await tester.pump(const Duration(milliseconds: 150));
    _drain(tester);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  setUpAll(isolateTestDatabases);

  setUpAll(() async {
    await loadAlexandria();
    for (final String name in _mockedChannels) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
              MethodChannel(name), (MethodCall call) async => null);
    }
    final String flutterRoot = Platform.environment['FLUTTER_ROOT'] ??
        '${Platform.environment['HOME']}/flutter';
    await _loadFont('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf', 'Roboto');
    await _loadFont(
        '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', 'Roboto');
    await _loadFont(
        '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
        'MaterialIcons');
  });

  tearDownAll(() => kOraHomeEnabled = false);

  testWidgets('home layout: settings section, then the reordered home',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    final app.DatabaseService db = app.DatabaseService.instance;
    await tester.runAsync(() async {
      await _seed(db);
      await pinRowDates(db);
      // اللي الإعدادات كانت هتحفظه: الحركات فوق، وستايل أزرق.
      await const HomeLayout(
        order: <HomeSection>[
          HomeSection.recent,
          HomeSection.spendToday,
          HomeSection.accounts,
          HomeSection.quickActions,
        ],
        style: kHomeStyleBlue,
      ).save(db);
    });

    // ١) الإعدادات من التطبيق نفسه، بالرئيسية القديمة (العلم مقفول).
    kOraHomeEnabled = false;
    await tester.pumpWidget(const app.SmartBankTrackerApp());
    await _settle(tester);
    await tester.tap(find.text('الإعدادات').last);
    await _settle(tester);
    await captureShot(tester, 'shots/ora-home-settings.png');

    // ٢) الرئيسية بالترتيب والستايل المحفوظين.
    kOraHomeEnabled = true;
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(const app.SmartBankTrackerApp());
    await _settle(tester);
    await captureShot(tester, 'shots/ora-home-custom.png');
  });
}
