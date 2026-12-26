// شارة «فخم»: بتظهر بس لما البيانات تقول فخم، ومابتحركش حاجة في الكارت.
//
// الفحص الأساسي: نفس الشاشة بنفس البيانات، مرة بدالة فخامة ومرة من غيرها —
// ارتفاع الصف ومكان اسم المتجر والمبلغ لازم يكونوا متطابقين بالظبط.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'shot_helper.dart';

import 'package:smart_bank_tracker_egypt/luxury_badge.dart';
import 'package:smart_bank_tracker_egypt/money_format.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:smart_bank_tracker_egypt/transactions_page.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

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

void _drain(WidgetTester tester) => drainPlatformExceptions(tester);

Future<void> _loadFont(String path, String family) async {
  final Uint8List bytes = File(path).readAsBytesSync();
  final FontLoader loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

Future<void> _settle(WidgetTester tester, {int rounds = 5}) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump(const Duration(milliseconds: 150));
    _drain(tester);
  }
}

Widget _harness(app.DatabaseService db, {LuxuryLookup? isLuxury}) {
  return MaterialApp(
    theme: harnessTheme(Brightness.dark),
    home: Directionality(
      textDirection: TextDirection.rtl,
      child: TransactionsPage(
        load: (TransactionsFilter filter, int limit, int offset) =>
            db.transactionsSearch(
              query: filter.query,
              type: filter.type,
              month: filter.month,
              billsOnly: filter.billsOnly,
              unlinkedOnly: filter.unlinkedOnly,
              sort: filter.sort,
              limit: limit,
              offset: offset,
            ),
        count: (TransactionsFilter filter) => db.transactionsSearchCount(
          query: filter.query,
          type: filter.type,
          month: filter.month,
          billsOnly: filter.billsOnly,
          unlinkedOnly: filter.unlinkedOnly,
        ),
        totals: (TransactionsFilter filter) => db.transactionsSearchTotals(
          query: filter.query,
          type: filter.type,
          month: filter.month,
          billsOnly: filter.billsOnly,
          unlinkedOnly: filter.unlinkedOnly,
        ),
        months: () => db.transactionMonths(),
        accounts: const <Map<String, dynamic>>[],
        onOpen: (Map<String, dynamic> _) {},
        isLuxury: isLuxury,
      ),
    ),
  );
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
            MethodChannel(name),
            (MethodCall call) async => null,
          );
    }
    final String flutterRoot =
        Platform.environment['FLUTTER_ROOT'] ??
        '${Platform.environment['HOME']}/flutter';
    await _loadFont(
      '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',
      'Roboto',
    );
    await _loadFont(
      '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',
      'Roboto',
    );
    await _loadFont(
      '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
      'MaterialIcons',
    );
  });

  testWidgets('الشارة بتظهر للمعلّم بس، ومابتحركش الكارت', (
    WidgetTester tester,
  ) async {
    // ٣٢٠: أضيق عرض، وأصعب حالة للشارة.
    tester.view.physicalSize = const Size(640, 1136);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    final app.DatabaseService db = app.DatabaseService.instance;
    await tester.runAsync(() async {
      await db.clearAllForTesting();
      await db.addAccount(
        bankName: 'البنك التجاري الدولي - CIB',
        accountType: 'debit_card',
        last4: '5207',
        initialBalance: 40000,
      );
      final int cib = ((await db.getAccounts()).first['id']) as int;
      final Database raw = await db.database;
      for (final List<Object?> row in <List<Object?>>[
        <Object?>[
          'CARREFOUR EGYPT',
          1240.50,
          'food',
          '2026-12-17T09:20:00.000',
        ],
        <Object?>['UBER EGYPT', 62.0, 'transport', '2026-12-16T20:05:00.000'],
      ]) {
        await raw.insert('transactions', <String, Object?>{
          'account_id': cib,
          'title': row[0],
          'type': 'debit',
          // piastres: العمود integer، والقيم فوق بالجنيه.
          'amount': ((row[1] as num) * 100).round(),
          'category': row[2],
          'raw_sms': 'رسالة تجريبية: ${row[0]}',
          'source_sender': 'CIB',
          'received_at': row[3],
          'dedupe_key': 'lux-${row[0]}',
          'created_at': row[3],
        });
      }
    });

    // القيمة المخزّنة نفسها بالقرش، مش مشتقة من الضرب بس: 1,240.50 جنيه = 124050.
    final List<Map<String, Object?>>? stored = await tester.runAsync(() async {
      final Database raw = await db.database;
      return raw.query(
        'transactions',
        columns: <String>['amount'],
        where: "title = 'CARREFOUR EGYPT'",
      );
    });
    expect(stored!.single['amount'], 124050);
    expect(stored.single['amount'], isA<int>());

    // (١) من غير بيانات فخامة: مفيش شارة، والصفوف زي ما هي.
    await tester.pumpWidget(_harness(db));
    await _settle(tester);
    expect(find.byType(LuxuryBadge), findsNothing);
    final double plainCardTop = tester
        .getRect(find.text('CARREFOUR EGYPT'))
        .top;
    final Finder amount = find.byWidgetPredicate(
      (Widget w) => w is MoneyText && w.data.contains('1,240.50'),
    );
    final Rect plainAmount = tester.getRect(amount.first);
    final Rect plainTitle = tester.getRect(find.text('CARREFOUR EGYPT'));

    // (٢) نفس الشاشة بدالة فخامة: شارة واحدة بس، على الصف المعلّم.
    await tester.pumpWidget(
      _harness(
        db,
        isLuxury: (Map<String, dynamic> row) =>
            row['title'] == 'CARREFOUR EGYPT',
      ),
    );
    await _settle(tester);
    expect(find.byType(LuxuryBadge), findsOneWidget);
    expect(
      tester.getRect(find.text('CARREFOUR EGYPT')).top,
      plainCardTop,
      reason: 'الشارة مابتحركش عنوان المتجر لتحت',
    );
    expect(
      tester.getRect(find.text('CARREFOUR EGYPT')),
      plainTitle,
      reason: 'اسم المتجر في نفس المكان بالحرف',
    );
    expect(
      tester.getRect(amount.first),
      plainAmount,
      reason: 'المبلغ في نفس المكان بالحرف',
    );
  });
}
