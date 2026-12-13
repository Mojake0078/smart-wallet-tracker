// مقارنة: كارت المعاملة زي ما هو في الكود النهاردة، وجنبه نفس الكارت بالقرارات
// الأربعة اللي محمد وافق عليها.
//
// مهم: النسخة التانية مش الباتشات 0015-0020 نفسها — الباتشات مش في الريبو ده
// ومش على الجهاز. دي إعادة بناء من القرارات الأربعة المكتوبة: لوجو البنك
// بصورته مع هامش، البلاطة بلون البنك، الرسالة الأصلية بأربع سطور، ومن غير
// شريحة «متصل». الاتنين بنفس الرسالة ونفس العرض عشان المقارنة تبقى عادلة.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/bank_card_theme.dart';
import 'package:smart_bank_tracker_egypt/bank_logo.dart';
import 'package:smart_bank_tracker_egypt/money_format.dart';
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

/// نفس كارت الكود، بالقرارات الأربعة بس.
class ApprovedCard extends StatelessWidget {
  const ApprovedCard({super.key, required this.data, required this.width});

  final TransactionCardData data;
  final double width;

  double _u(double pct) => width * pct / 100.0;

  @override
  Widget build(BuildContext context) {
    const Color accent = Color(0xFFB3453F);
    final double logoHeight = _u(5.6); // ٢٤ بكسل على عرض ٤١١
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: _u(3.4), vertical: _u(2.6)),
        decoration: BoxDecoration(
          color: const Color(0xFF1D282C),
          borderRadius: BorderRadius.circular(_u(4.0)),
          border: Border.all(color: accent.withOpacity(0.35), width: _u(0.25)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Row(
              children: <Widget>[
                // اللوجو بصورته على بلاطة بلون البنك، والهامش جوه البلاطة.
                Container(
                  padding: EdgeInsets.all(_u(0.8)),
                  decoration: BoxDecoration(
                    color: data.bankTheme.primary,
                    borderRadius: BorderRadius.circular(_u(1.2)),
                  ),
                  child: BankLogo(
                    number: 10,
                    height: logoHeight,
                    fallbackLetters: data.bankTheme.logoLetters,
                    fallbackColor: data.bankTheme.primary,
                  ),
                ),
                SizedBox(width: _u(1.6)),
                Expanded(
                  child: Text(data.bankTheme.nameAr,
                      maxLines: 1,
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: _u(3.2),
                          fontWeight: FontWeight.bold)),
                ),
                if (data.timeText != null)
                  Text(data.timeText!,
                      textDirection: TextDirection.ltr,
                      style: TextStyle(
                          color: const Color(0xFF9CA3AF), fontSize: _u(2.6))),
              ],
            ),
            SizedBox(height: _u(2.0)),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Row(
                  textDirection: TextDirection.rtl,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: <Widget>[
                    MoneyText('-${data.amountText}',
                        textDirection: TextDirection.ltr,
                        style: TextStyle(
                            color: accent,
                            fontSize: _u(7.2),
                            fontWeight: FontWeight.w800)),
                    SizedBox(width: _u(1.2)),
                    Text('ج.م',
                        style: TextStyle(color: accent, fontSize: _u(2.9))),
                  ],
                ),
              ),
            ),
            SizedBox(height: _u(1.8)),
            _fact('التاجر', data.merchant ?? 'مش مقروء'),
            _fact('التاريخ المسجّل', data.dateText ?? 'مش مقروء'),
            _fact('آخر ٤ أرقام', '•••• ${data.last4 ?? ''}'),
            if (data.availableLimit != null)
              _fact('الحد الائتماني المتاح', formatMoney(data.availableLimit!)),
            SizedBox(height: _u(1.6)),
            Divider(color: const Color(0xFF2C3639), height: _u(1.2)),
            SizedBox(height: _u(1.0)),
            Text('الرسالة الأصلية',
                style:
                    TextStyle(color: const Color(0xFF9CA3AF), fontSize: _u(2.4))),
            SizedBox(height: _u(0.8)),
            // أربع سطور وبس.
            Text(data.rawText,
                textDirection: TextDirection.ltr,
                textAlign: TextAlign.start,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    color: const Color(0xFFB9C1C6),
                    fontSize: _u(2.35),
                    height: 1.35)),
          ],
        ),
      ),
    );
  }

  Widget _fact(String label, String value) => Padding(
        padding: EdgeInsets.only(bottom: _u(0.7)),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            SizedBox(
              width: _u(24),
              child: Text(label,
                  maxLines: 1,
                  style: TextStyle(
                      color: const Color(0xFF9CA3AF), fontSize: _u(2.55))),
            ),
            Expanded(
              child: Text(value,
                  maxLines: 2,
                  style: TextStyle(color: Colors.white, fontSize: _u(2.75))),
            ),
          ],
        ),
      );
}

Widget _label(String text) => Padding(
      padding: const EdgeInsets.only(bottom: 6, top: 10),
      child: Text(text,
          style: const TextStyle(
              fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF6B7280))),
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
              builder: (BuildContext ctx, BoxConstraints c) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  _label('الكود النهاردة'),
                  TransactionCard(data: _data(), width: c.maxWidth),
                  _label('بالقرارات الأربعة (إعادة بناء، مش الباتش)'),
                  ApprovedCard(data: _data(), width: c.maxWidth),
                ],
              ),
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
    // اللوجو ملف صورة: بيتفك في زمن حقيقي مش في ساعة الاختبار الوهمية.
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    await captureShot(tester, path);
  }

  testWidgets('card comparison, dark', (WidgetTester tester) async {
    await shot(tester, true, 'shots/tx-card-compare-dark.png');
  });

  testWidgets('card comparison, light', (WidgetTester tester) async {
    await shot(tester, false, 'shots/tx-card-compare-light.png');
  });
}
