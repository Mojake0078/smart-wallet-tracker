// لقطات شاشات «الفهم والتحليل» الأربعة، وكل واحدة على بيانات ثابتة.
//
// التاريخ مثبّت (17/12/2026 الساعة 20:00) عشان اللقطة ما تتحركش مع كل يوم،
// والبيانات مكتوبة هنا مش مسحوبة من قاعدة: اللقطة بتصوّر الشاشة، مش بتصوّر
// بيانات المستخدم.
//
// الملف ده في `test/` مش في `test/tracks/` عن قصد: `shot_helper` بيقرا المسار
// من جذر المشروع (`test/<path>`) و`matchesGoldenFile` بيقراه من مجلد ملف
// الاختبار، فالاتنين ما يتفقوش غير لما الملف يبقى جنب `test/shots` مباشرة —
// ونفس مكان باقي ملفات اللقطات في المشروع.
//
// الصورة المرجعية الغايبة بتتكتب في `test/shots` والاختبار بيفشل باسمها،
// والصور بتروح كمان لـ`test/failures` — نفس مسار `shot_helper` اللي باقي
// اللقطات في المشروع بتمشي عليه.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/app_theme.dart';
import 'package:smart_bank_tracker_egypt/budgets.dart';
import 'package:smart_bank_tracker_egypt/review_queue.dart';
import 'package:smart_bank_tracker_egypt/tracks/insight/insight_anomaly_screen.dart';
import 'package:smart_bank_tracker_egypt/tracks/insight/insight_day_close.dart';
import 'package:smart_bank_tracker_egypt/tracks/insight/insight_day_close_screen.dart';
import 'package:smart_bank_tracker_egypt/tracks/insight/insight_pending_screen.dart';
import 'package:smart_bank_tracker_egypt/tracks/insight/insight_period_screen.dart';
import 'package:smart_bank_tracker_egypt/tracks/insight/insight_snapshot.dart';

import 'shot_helper.dart';

final DateTime _now = DateTime(2026, 12, 17, 20);

Future<void> _loadFontFile(String path, String family) async {
  final File file = File(path);
  if (!file.existsSync()) {
    throw StateError('خط مش موجود: $path');
  }
  final FontLoader loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(
        ByteData.view(Uint8List.fromList(file.readAsBytesSync()).buffer)));
  await loader.load();
}

int _id = 1;

Map<String, dynamic> _tx({
  required String title,
  required double amount,
  required DateTime at,
  String type = 'debit',
  String category = 'food',
  String? sender,
  String? tail,
}) =>
    <String, dynamic>{
      'id': _id++,
      'title': title,
      'type': type,
      'amount': amount,
      'category': category,
      'source_sender': sender,
      'account_tail': tail,
      'received_at': at.toIso8601String(),
      'created_at': at.toIso8601String(),
    };

/// بيانات ثابتة: شهرين ماضيين فيهم مصروف يومي، وفواتير كارفور الشهرية،
/// والنهارده يوم غالي.
List<Map<String, dynamic>> _rows() {
  _id = 1;
  final List<Map<String, dynamic>> rows = <Map<String, dynamic>>[
    for (int day = 1; day <= 20; day++)
      _tx(
        title: 'سوبر ماركت',
        amount: 90 + (day * 7) % 120,
        at: DateTime(2026, 11, day, 19),
        sender: 'CIB',
        tail: '6520',
      ),
    _tx(title: 'CARREFOUR', amount: 620, at: DateTime(2026, 10, 6, 18)),
    _tx(title: 'CARREFOUR', amount: 700, at: DateTime(2026, 11, 6, 18)),
    _tx(title: 'CARREFOUR', amount: 655, at: DateTime(2026, 11, 28, 18)),
    _tx(
      title: 'TALABAT',
      amount: 240,
      at: DateTime(2026, 12, 4, 21),
      sender: 'CIB',
      tail: '6520',
    ),
    _tx(title: 'TALABAT', amount: 190, at: DateTime(2026, 12, 9, 21)),
    _tx(title: 'محطة بنزين', amount: 450, at: DateTime(2026, 12, 11, 8)),
    _tx(
      title: 'مرتب',
      amount: 18000,
      type: 'credit',
      category: 'income',
      at: DateTime(2026, 12, 1, 9),
    ),
    _tx(title: 'CARREFOUR', amount: 1850, at: DateTime(2026, 12, 17, 13)),
    _tx(title: 'TALABAT', amount: 310, at: DateTime(2026, 12, 17, 20)),
  ];
  return rows;
}

InsightSnapshot _snapshot({List<ReviewMessage> pending = const <ReviewMessage>[]}) =>
    InsightSnapshot(
      now: _now,
      transactions: _rows(),
      accounts: const <InsightAccount>[
        InsightAccount(
          id: 1,
          bankName: 'CIB',
          last4: '6520',
          balance: 18450,
          accountType: 'bank_current',
        ),
        InsightAccount(
          id: 2,
          bankName: 'NBE',
          last4: '4512',
          balance: 3200,
          accountType: 'debit_card',
        ),
      ],
      budgets: const <CategoryBudget>[
        CategoryBudget(categoryId: 'food', monthlyLimit: 4000),
        CategoryBudget(categoryId: 'restaurants', monthlyLimit: 1200),
      ],
      monthlyCommitments: 1500,
      subscriptionCount: 2,
      instalmentPlanCount: 1,
      pendingMessages: pending,
    );

List<ReviewMessage> _pending() => <ReviewMessage>[
      ReviewMessage(
        id: 1,
        messageKey: 'a',
        sender: '01099998888',
        body: 'تم خصم مبلغ 250.00 جم من بطاقة تنتهي بـ 9999 بتاريخ 16/12/2026',
        receivedAt: DateTime(2026, 12, 16, 21, 5),
        status: ReviewStatus.pending,
      ),
      ReviewMessage(
        id: 2,
        messageKey: 'b',
        sender: 'CIB',
        body: 'تم خصم مبلغ 180.00 جم من بطاقة تنتهي بـ 7777 بتاريخ 15/12/2026',
        receivedAt: DateTime(2026, 12, 15, 18, 40),
        status: ReviewStatus.pending,
      ),
    ];

Widget _app(Widget home, {bool dark = false}) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: dark ? AppTheme.dark() : AppTheme.light(),
      home: home,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await loadAlexandria();
    final String flutterRoot = Platform.environment['FLUTTER_ROOT'] ??
        '${Platform.environment['HOME']}/flutter';
    await _loadFontFile(
        '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf', 'Roboto');
    await _loadFontFile(
        '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
        'MaterialIcons');
    await _loadFontFile('assets/fonts/phosphor/Phosphor-Regular.ttf', 'Phosphor');
  });

  setUp(() {
    _id = 1;
  });

  testWidgets('أعلى من المعتاد — فاتح وغامق', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_app(
      InsightAnomalyScreen(load: () async => _snapshot()),
    ));
    await tester.pumpAndSettle();
    await captureShot(tester, 'shots/ora-insight-anomaly-light.png');

    await tester.pumpWidget(_app(
      InsightAnomalyScreen(load: () async => _snapshot()),
      dark: true,
    ));
    await tester.pumpAndSettle();
    await captureShot(tester, 'shots/ora-insight-anomaly-dark.png');
  });

  testWidgets('تحليلات الفترة — بالتصنيف وبالتاجر', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_app(
      InsightPeriodScreen(load: () async => _snapshot()),
    ));
    await tester.pumpAndSettle();
    await captureShot(tester, 'shots/ora-insight-period-light.png');

    await tester.tap(find.byKey(const Key('insight-period-mode-merchants')));
    await tester.pumpAndSettle();
    await captureShot(tester, 'shots/ora-insight-period-merchants-light.png');
  });

  testWidgets('قفل اليوم والدرجة', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_app(
      InsightDayCloseScreen(
        load: () async => _snapshot(),
        store: MemoryDayCloseStore(
          const DayCloseBook.empty()
              .withClose(DayClose(
                day: '2026-12-15',
                closedAt: DateTime(2026, 12, 15, 22),
                spent: 320,
                income: 0,
                refund: 0,
                count: 3,
              ))
              .withClose(DayClose(
                day: '2026-12-16',
                closedAt: DateTime(2026, 12, 16, 22, 10),
                spent: 275,
                income: 0,
                refund: 0,
                count: 2,
              )),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    await captureShot(tester, 'shots/ora-insight-day-close-light.png');

  });

  testWidgets('رسايل من مصدر مجهول', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_app(
      InsightPendingScreen(
        load: () async => _snapshot(pending: _pending()),
        onConfirm: (ReviewMessage message) async {},
        onDismiss: (ReviewMessage message) async {},
      ),
    ));
    await tester.pumpAndSettle();
    await captureShot(tester, 'shots/ora-insight-pending-light.png');
  });
}
