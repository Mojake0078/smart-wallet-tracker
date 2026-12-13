// لقطات شاشة البطاقة كحساب: الوضع الغامق والفاتح، والحالة اللي فيها الحد
// متسجل والحالة اللي لسه مش متسجل.
//
// البيانات ثابتة هنا، والشاشة بتاخد كل حاجة كـparameter، فاللقطة بتتقارن
// بالصورة المرجعية من غير قاعدة ولا رسالة بنك.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/card_account_page.dart';

import 'shot_helper.dart';

CardAccountData _populated() => const CardAccountData(
      bankName: 'البنك التجاري الدولي - CIB',
      last4: '6520',
      productName: 'Titanium',
      available: 47700,
      creditLimit: 60000,
      statementDay: 25,
      dueDay: 5,
      purchases: <CardPurchase>[
        CardPurchase(
            title: 'CARREFOUR EGYPT',
            amount: 1240.50,
            dateText: '10/12/2026',
            timeText: '18:20'),
        CardPurchase(
            title: 'AMAZON EG',
            amount: 899.00,
            dateText: '08/12/2026',
            timeText: '11:05'),
        CardPurchase(
            title: 'UBER TRIP',
            amount: 62.00,
            dateText: '07/12/2026',
            timeText: '22:41'),
      ],
    );

/// نفس البطاقة قبل ما يكتب أي حاجة: المتاح معروف من الرسالة، والتلاتة لأ.
CardAccountData _unrecorded() => const CardAccountData(
      bankName: 'البنك التجاري الدولي - CIB',
      last4: '6520',
      productName: 'Titanium',
      available: 47700,
      purchases: <CardPurchase>[],
    );

Widget _page(CardAccountData data, {required bool dark}) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(),
      home: CardAccountPage(
        data: data,
        dark: dark,
        onSaveSettings: ({double? creditLimit, int? statementDay, int? dueDay}) async {},
      ),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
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

  Future<void> shot(WidgetTester tester, String path) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    await captureShot(tester, path);
  }

  testWidgets('card as account, dark', (WidgetTester tester) async {
    await tester.pumpWidget(_page(_populated(), dark: true));
    await shot(tester, 'shots/card-account-dark.png');
  });

  testWidgets('card as account, light', (WidgetTester tester) async {
    await tester.pumpWidget(_page(_populated(), dark: false));
    await shot(tester, 'shots/card-account-light.png');
  });

  testWidgets('card as account, nothing recorded yet, dark',
      (WidgetTester tester) async {
    await tester.pumpWidget(_page(_unrecorded(), dark: true));
    await shot(tester, 'shots/card-account-empty-dark.png');
  });

  testWidgets('card as account, nothing recorded yet, light',
      (WidgetTester tester) async {
    await tester.pumpWidget(_page(_unrecorded(), dark: false));
    await shot(tester, 'shots/card-account-empty-light.png');
  });
}
