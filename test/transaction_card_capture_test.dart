// كارت المعاملة زي ما هو في الكود النهاردة، لوحده، على مقاس تليفون.
//
// الرسالة اللي تحت الكارت رسالة CIB حقيقية بنفس شكل رسايله: خصم من بطاقة
// منتهية بـ 6520 عند CARREFOUR، ومعاها الرصيد المتاح.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/bank_card_theme.dart';
import 'package:smart_bank_tracker_egypt/transaction_card.dart';

import 'shot_helper.dart';

const String _rawCib =
    'CIB: Your Credit Card ending 6520 was used for EGP 1,240.50 at CARREFOUR on 10-DEC-2026 18:20. Available credit limit is EGP 47,519.00.';

TransactionCardData _data() => TransactionCardData(
      bankTheme: cardThemeFor('cib'),
      amount: 1240.50,
      direction: TxDirection.expense,
      merchant: 'CARREFOUR',
      dateText: '10 ديسمبر 2026',
      timeText: '18:20',
      last4: '6520',
      availableLimit: 47519.00,
      rawText: _rawCib,
    );

Widget _screen({required bool dark}) {
  final ThemeData theme = dark ? ThemeData.dark() : ThemeData.light();
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: theme,
    home: Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor:
            dark ? const Color(0xFF0B1315) : const Color(0xFFF4F6F7),
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: Align(
            alignment: Alignment.topCenter,
            child: LayoutBuilder(
              builder: (BuildContext ctx, BoxConstraints c) =>
                  TransactionCard(data: _data(), width: c.maxWidth),
            ),
          ),
        ),
      ),
    ),
  );
}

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

  Future<void> shot(WidgetTester tester, bool dark, String path) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_screen(dark: dark));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    await captureShot(tester, path);
  }

  testWidgets('transaction card, dark', (WidgetTester tester) async {
    await shot(tester, true, 'shots/tx-card-dark.png');
  });

  testWidgets('transaction card, light', (WidgetTester tester) async {
    await shot(tester, false, 'shots/tx-card-light.png');
  });
}
