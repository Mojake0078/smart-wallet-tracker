// Renders the transaction card for three of Mohamed's real bank SMS and proves
// with measured rectangles that nothing is clipped or overlapping.
//
// The message text below is quoted verbatim from his own messages (WhatsApp,
// 10 Dec 2026, 00:25). Nothing here is imported by lib/main.dart.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/bank_card_theme.dart';
import 'package:smart_bank_tracker_egypt/transaction_card.dart';
import 'shot_helper.dart';
import 'package:smart_bank_tracker_egypt/money_format.dart';

Future<void> _font(String path, String family) async {
  final File f = File(path);
  if (!f.existsSync()) {
    throw StateError('font missing: $path');
  }
  final FontLoader l = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.view(Uint8List.fromList(f.readAsBytesSync()).buffer)));
  await l.load();
}

/// The three cards, each grounded in one real message.
final List<TransactionCardData> kTx = <TransactionCardData>[
  TransactionCardData(
    bankTheme: kBankCardThemes['cib']!,
    amount: 3399,
    direction: TxDirection.expense,
    merchant: 'kargor',
    dateText: '01/12/2026',
    timeText: '20:34',
    last4: '4456',
    availableLimit: 23002,
    // كارت ائتمان CIB من السجل (رقم ١٠): لوجو البنك بدل الحروف، والاسم
    // «الحد الائتماني المتاح».
    bankNumber: 10,
    isCreditCard: true,
    rawText:
        'Valued customer, Your credit card XXX-4456 was charged for EGP3399 on 01/12/26 20:34:34 in kargor . Your available limit is now 23002',
  ),
  TransactionCardData(
    bankTheme: kBankCardThemes['instapay']!,
    amount: 2552.55,
    direction: TxDirection.expense,
    dateText: '04/12/2026',
    timeText: '16:04',
    last4: null,
    rawText:
        '.Transfer of EGP 2552.55 has been instantly debited from your account XXX005 through IPN on 04-12-2026 16:04 with Ref. b64h95vb.',
  ),
  TransactionCardData(
    bankTheme: kBankCardThemes['nbe']!,
    amount: 2550,
    direction: TxDirection.income,
    dateText: '12/04/2026',
    timeText: '16:04',
    last4: '045',
    rawText:
        'تم إضافة تحويل لحظي لحسابكم رقم 045 بمبلغ 2550.00 جم من hghg yhu jjj رقم مرجعي 533575629075 يوم 12-04 الساعة 16:04 للمزيد اتصل بـ 19623',
  ),
];

void main() {
  setUpAll(() async {
    // خط التطبيق: الكارت بيرسم بنمط الثيم، فلازم الخط يكون مسجّل وإلا
    // بيقع على خط الاختبار الافتراضي اللي بيرسم مربعات سودة.
    await loadAlexandria();
    const String noto = '/usr/share/fonts/truetype/noto';
    await _font('$noto/NotoSansArabic-Regular.ttf', 'AppFont');
    await _font('$noto/NotoSansArabic-Bold.ttf', 'AppFont');
    await _font('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf', 'LatinFill');
    await _font('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', 'LatinFill');
  });

  testWidgets('transaction cards: nothing clipped, nothing overlapping', (WidgetTester tester) async {
    const double w = 360;
    tester.view.physicalSize = const Size(w, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        fontFamily: 'AppFont',
        fontFamilyFallback: const <String>['LatinFill'],
        scaffoldBackgroundColor: const Color(0xFF0C1618),
      ),
      home: Scaffold(
        body: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (int i = 0; i < kTx.length; i++) ...<Widget>[
                  TransactionCard(key: Key('tx-$i'), data: kTx[i], width: w - 24),
                  const SizedBox(height: 10),
                ],
              ],
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    for (int i = 0; i < kTx.length; i++) {
      final Rect card = tester.getRect(find.byKey(Key('tx-$i')));
      final Finder inCard = find.descendant(of: find.byKey(Key('tx-$i')), matching: find.byType(Text));
      final Finder amount = find.descendant(
          of: find.byKey(Key('tx-$i')),
          matching: find.textContaining(
              '${kTx[i].direction == TxDirection.income ? '+' : kMinusSign}${kTx[i].amountText}'));
      final Rect amt = tester.getRect(amount.first);
      final Rect merchant = tester.getRect(
          find.descendant(of: find.byKey(Key('tx-$i')), matching: find.byKey(const Key('tx-merchant'))));
      final Rect raw = tester.getRect(
          find.descendant(of: find.byKey(Key('tx-$i')), matching: find.byKey(const Key('tx-raw'))));
      expect(inCard, findsWidgets);

      final bool amountIn = card.contains(amt.topLeft) && card.contains(amt.bottomRight);
      final bool merchantIn =
          card.contains(merchant.topLeft) && card.contains(merchant.bottomRight);
      final bool rawIn = card.contains(raw.topLeft) && card.contains(raw.bottomRight);
      final bool amountAboveMerchant = amt.bottom <= merchant.top + 0.5;

      // ignore: avoid_print
      print('TX$i rects card=$card amt=$amt merchant=$merchant');
      // ignore: avoid_print
      print('TX$i card=${card.width.toStringAsFixed(1)}x${card.height.toStringAsFixed(1)} '
          'amount_in=$amountIn merchant_in=$merchantIn raw_in=$rawIn '
          'amount_above_merchant=$amountAboveMerchant');

      expect(amountIn, isTrue, reason: 'card $i: amount outside the card');
      expect(merchantIn, isTrue, reason: 'card $i: merchant line outside the card');
      expect(rawIn, isTrue, reason: 'card $i: original message clipped');
      expect(amountAboveMerchant, isTrue, reason: 'card $i: amount overlaps the facts');
    }

    if (File('test/shots/render-tx-360.png').existsSync()) {
      await expectLater(find.byType(Scaffold), matchesGoldenFile('shots/render-tx-360.png'));
    }
  });
}
