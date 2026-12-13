// لقطة شاشة «رسايل محتاجة مراجعة» — من نفس شجرة الويدجت الحقيقية، من غير
// محاكي. الأسماء: shots/review-queue-dark.png و shots/review-queue-light.png.
//
// الصورة المرجعية بتتاخد من أرتيفاكت الـCI بس، زي باقي اللقطات.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/review_queue.dart';
import 'package:smart_bank_tracker_egypt/review_queue_page.dart';

import 'shot_helper.dart';

Future<void> _loadFont(String path, String family) async {
  final bytes = File(path).readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(
        Future<ByteData>.value(ByteData.view(Uint8List.fromList(bytes).buffer)));
  await loader.load();
}

ReviewMessage _message(int id, String sender, String body, DateTime at) =>
    ReviewMessage(
      id: id,
      messageKey: 'capture-$id',
      sender: sender,
      body: body,
      receivedAt: at,
      status: ReviewStatus.pending,
    );

final List<ReviewMessage> _messages = <ReviewMessage>[
  _message(
    1,
    'NBE',
    'رمز التحقق الخاص بك هو 849201 لإتمام عملية بمبلغ 5,000.00 جم. لا تشارك الرمز مع أحد.',
    DateTime(2026, 12, 12, 21, 14),
  ),
  _message(
    2,
    'CIB',
    'عزيزنا العميل، كشف حسابك لشهر نوفمبر متاح الآن على تطبيق CIB. للاستفسار 19666.',
    DateTime(2026, 12, 12, 9, 2),
  ),
  _message(
    3,
    'QNB',
    'Declined: Transaction of EGP 5,000.00 on card ***6520 at IKEA EGYPT on 10/12/2026 was declined due to insufficient funds.',
    DateTime(2026, 12, 10, 19, 40),
  ),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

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
    await _loadFont(
        '$materialFonts/MaterialIcons-Regular.otf', 'MaterialIcons');
  });

  Future<void> render(WidgetTester tester, Brightness brightness) async {
    tester.view.physicalSize = const Size(1080, 2400); // 411 x 914 @2.625
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      theme: ThemeData(
        brightness: brightness,
        fontFamily: 'Alexandria',
        scaffoldBackgroundColor: brightness == Brightness.dark
            ? const Color(0xFF0B1315)
            : const Color(0xFFF8FAFC),
        cardColor:
            brightness == Brightness.dark ? const Color(0xFF132024) : Colors.white,
        primaryColor: brightness == Brightness.dark
            ? const Color(0xFF10B981)
            : const Color(0xFF065F46),
      ).copyWith(
        textTheme: ThemeData(brightness: brightness)
            .textTheme
            .apply(fontFamily: 'Alexandria', fontFamilyFallback: <String>['Roboto']),
      ),
      home: ReviewQueuePage(
        load: () async => _messages,
        dismiss: (int id, String reason) async {},
        createTransaction: (ReviewTransactionDraft draft) async => 1,
        createTransactionOnAccounts: (ReviewTransactionDraft draft) async => 1,
        loadAccounts: () async => const <Map<String, dynamic>>[],
        matchAccounts: (String sender, String body) async =>
            const <Map<String, dynamic>>[],
      ),
    ));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 120));
      drainPlatformExceptions(tester);
    }
  }

  testWidgets('capture the review queue in both themes',
      (WidgetTester tester) async {
    await render(tester, Brightness.dark);
    await captureShot(tester, 'shots/review-queue-dark.png');
  });

  // رسالة بتطابق حسابين: المستخدم بيشوف اللي هيحصل لكل حساب، وقبل ما يأكد
  // بيشوف إن اختيار الاتنين معناه إن المبلغ هيتحسب مرتين.
  Future<void> renderMulti(WidgetTester tester, Brightness brightness) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    const List<Map<String, dynamic>> accounts = <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 1,
        'bank_name': 'CIB',
        'account_type': 'credit_card',
        'last4': '6520',
        'balance': 1000.0,
        'closed_at': null,
      },
      <String, dynamic>{
        'id': 2,
        'bank_name': 'CIB',
        'account_type': 'bank_current',
        'last4': '4411',
        'balance': 5000.0,
        'closed_at': null,
      },
    ];
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      theme: ThemeData(
        brightness: brightness,
        fontFamily: 'Alexandria',
        scaffoldBackgroundColor: brightness == Brightness.dark
            ? const Color(0xFF0B1315)
            : const Color(0xFFF8FAFC),
        cardColor:
            brightness == Brightness.dark ? const Color(0xFF132024) : Colors.white,
        primaryColor: brightness == Brightness.dark
            ? const Color(0xFF10B981)
            : const Color(0xFF065F46),
      ).copyWith(
        textTheme: ThemeData(brightness: brightness).textTheme.apply(
            fontFamily: 'Alexandria',
            fontFamilyFallback: <String>['Roboto']),
      ),
      home: ReviewQueuePage(
        load: () async => <ReviewMessage>[
          _message(
            9,
            'CIB',
            'تم خصم 250.00 جم من بطاقتك رقم 6520 عند CARREFOUR يوم 10/12/2026.',
            DateTime(2026, 12, 10, 18, 20),
          ),
        ],
        dismiss: (int id, String reason) async {},
        createTransaction: (ReviewTransactionDraft draft) async => 1,
        createTransactionOnAccounts: (ReviewTransactionDraft draft) async => 2,
        loadAccounts: () async => accounts,
        matchAccounts: (String sender, String body) async => accounts,
      ),
    ));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 120));
      drainPlatformExceptions(tester);
    }
    await tester.tap(find.byKey(const Key('review-create-9')));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 120));
      drainPlatformExceptions(tester);
    }
    // اختيار الاتنين: السطر بيقول إن المبلغ هيتحسب مرتين.
    await tester.tap(find.byKey(const Key('review-account-1')));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 120));
      drainPlatformExceptions(tester);
    }
    await tester.tap(find.byKey(const Key('review-account-2')));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 120));
      drainPlatformExceptions(tester);
    }
  }

  testWidgets('capture the multi account review row (dark)',
      (WidgetTester tester) async {
    await renderMulti(tester, Brightness.dark);
    await captureShot(tester, 'shots/review-multi-dark.png');
  });

  testWidgets('capture the multi account review row (light)',
      (WidgetTester tester) async {
    await renderMulti(tester, Brightness.light);
    await captureShot(tester, 'shots/review-multi-light.png');
  });

  testWidgets('capture the review queue in the light theme',
      (WidgetTester tester) async {
    await render(tester, Brightness.light);
    await captureShot(tester, 'shots/review-queue-light.png');
  });
}
