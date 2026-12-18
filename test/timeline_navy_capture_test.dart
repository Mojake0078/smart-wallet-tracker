// لقطة التايم لاين: الحركات موصولة بنقط وخط زي أورا، في الوضع الغامق الحالي
// وفي الثيم الكحلي الجديد.
//
// البيانات فيها الحالتين اللي الطلب بيتكلم عنهم: يوم فيه حركة واحدة، ويوم
// فيه حركتين بنفس الوقت بالظبط.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/app_theme.dart';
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
    // piastres: العمود integer في المخطط الجديد، والقيمة اللي فوق بالجنيه.
    'amount': (amount * 100).round(),
    'category': category,
    'raw_sms': 'رسالة تجريبية: $title',
    'source_sender': sender,
    'received_at': at.toIso8601String(),
    'dedupe_key': 'timeline-$title-${at.toIso8601String()}',
    'created_at': at.toIso8601String(),
  });
}

Future<void> _seed(app.DatabaseService db) async {
  await db.clearAllForTesting();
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
  final List<Map<String, dynamic>> accounts = await db.getAccounts();
  int idOf(String last4) => accounts
      .firstWhere((Map<String, dynamic> a) => a['last4'] == last4)['id'] as int;

  // تواريخ مثبّتة (مش «النهاردة») عشان اللقطة تفضل نفسها كل يوم.
  final DateTime today = DateTime(2026, 12, 17, 9, 20);
  // حركتين بنفس الوقت بالظبط: لازم كل واحدة تاخد نقطتها والخط يفضل واصل.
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
      at: today,
      accountId: idOf('4512'));
  await _insertTx(db,
      title: 'CARREFOUR EGYPT',
      type: 'debit',
      amount: 1240.50,
      category: 'food',
      at: today.subtract(const Duration(days: 1, hours: -3)),
      accountId: idOf('4512'));
  // يوم فيه دخل ومصروف: نقطة المرتب خضرا، والمصروف رمادية.
  await _insertTx(db,
      title: 'راتب الشركة',
      type: 'credit',
      amount: 15000,
      category: 'salary',
      at: today.subtract(const Duration(days: 2)),
      accountId: idOf('4512'),
      sender: 'NBE');
  await _insertTx(db,
      title: 'VODAFONE',
      type: 'debit',
      amount: 250,
      category: 'internet_mobile',
      at: today.subtract(const Duration(days: 2, hours: -2)),
      accountId: idOf('3091'),
      sender: 'BM');
  // يوم فيه حركة واحدة: نقطة لوحدها، من غير خط طالع منها ولا داخل.
  await _insertTx(db,
      title: 'AMAZON.EG',
      type: 'debit',
      amount: 800,
      category: 'shopping',
      at: today.subtract(const Duration(days: 3)),
      accountId: idOf('3091'),
      sender: 'BM');
}

Future<void> _settle(WidgetTester tester, {int rounds = 5}) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 350)));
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

  tearDownAll(() {
    kNavySkin.value = false;
  });

  testWidgets('timeline connector, dark and navy', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    final app.DatabaseService db = app.DatabaseService.instance;
    await tester.runAsync(() async {
      await _seed(db);
    });

    kNavySkin.value = false;
    await tester.pumpWidget(const app.SmartBankTrackerApp());
    await _settle(tester);

    Future<void> openAll() async {
      final Finder open = find.byKey(const Key('tx-open-all'));
      for (var i = 0; i < 16 && open.evaluate().isEmpty; i++) {
        await tester.dragFrom(const Offset(205, 620), const Offset(0, -300));
        await tester.pump(const Duration(milliseconds: 200));
        _drain(tester);
      }
      await tester.tap(open.first);
      await _settle(tester);
    }

    await openAll();
    // كل حركة ليها نقطة، والنقطة الخضرا للدخل بس.
    expect(find.byKey(const Key('tx-dot-out')), findsNWidgets(5));
    expect(find.byKey(const Key('tx-dot-income')), findsOneWidget);
    await captureShot(tester, 'shots/timeline-dark.png');

    // الثيم الكحلي على نفس الشاشة، من غير ما نقفلها.
    kNavySkin.value = true;
    await _settle(tester, rounds: 3);
    await captureShot(tester, 'shots/timeline-navy.png');

    // الإعدادات في الكحلي: سويتش الثيم الجديد جنب الوضع الليلي.
    await tester.binding.handlePopRoute();
    await _settle(tester, rounds: 3);
    await tester.tap(find.text('الإعدادات').last);
    await _settle(tester);
    await captureShot(tester, 'shots/navy-settings.png');
  });
}
