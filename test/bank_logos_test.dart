// The bank logo sheet: every logo we have, drawn on the plate its colours need,
// plus a check that each asset actually contains ink (a logo that failed to
// rasterise would show up as an empty box, which is what this guards against).
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/bank_logo.dart';

Future<void> _font(String path, String family) async {
  final File f = File(path);
  if (!f.existsSync()) {
    throw StateError('font missing: $path');
  }
  final FontLoader l = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.view(Uint8List.fromList(f.readAsBytesSync()).buffer)));
  await l.load();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    const String noto = '/usr/share/fonts/truetype/noto';
    await _font('$noto/NotoSansArabic-Regular.ttf', 'AppFont');
    await _font('$noto/NotoSansArabic-Bold.ttf', 'AppFont');
    await _font('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf', 'LatinFill');
  });

  test('every logo asset has ink, not an empty box', () async {
    final List<int> numbers = kBankLogos.keys.toList()..sort();
    int bad = 0;
    for (final int n in numbers) {
      final BankLogoAsset logo = kBankLogos[n]!;
      final ByteData data = await rootBundle.load(logo.asset);
      final ui.Codec codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      final ui.FrameInfo frame = await codec.getNextFrame();
      final ByteData? rgba = await frame.image.toByteData(format: ui.ImageByteFormat.rawRgba);
      expect(rgba, isNotNull, reason: 'logo $n could not be decoded');
      final Uint8List px = rgba!.buffer.asUint8List();
      int visible = 0;
      int dark = 0;
      int light = 0;
      for (int i = 0; i < px.length; i += 4) {
        final int a = px[i + 3];
        if (a > 24) {
          visible++;
          final int lum = ((px[i] * 299 + px[i + 1] * 587 + px[i + 2] * 114) ~/ 1000);
          if (lum < 110) {
            dark++;
          } else if (lum > 170) {
            light++;
          }
        }
      }
      final double coverage = visible / (px.length / 4);
      final bool ok = coverage > 0.005 && visible > 200;
      if (!ok) {
        bad++;
      }
      // ignore: avoid_print
      print('LOGO $n ${frame.image.width}x${frame.image.height} '
          'coverage=${(coverage * 100).toStringAsFixed(1)}% dark=$dark light=$light '
          'plate=${logo.needsLightPlate ? "light" : "dark"} ok=$ok');
      expect(ok, isTrue, reason: 'logo $n is blank or almost blank');
    }
    expect(bad, 0);
    // ignore: avoid_print
    print('LOGO_TOTAL n=${numbers.length} blank=$bad');
  });

  testWidgets('logo sheet renders every logo', (WidgetTester tester) async {
    final List<int> numbers = kBankLogos.keys.toList()..sort();
    tester.view.physicalSize = const Size(360, 1180);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        fontFamily: 'AppFont',
        fontFamilyFallback: const <String>['LatinFill'],
        useMaterial3: true,
      ),
      home: Scaffold(
        backgroundColor: const Color(0xFF0C1618),
        body: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (int row = 0; row < (numbers.length / 3).ceil(); row++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: <Widget>[
                      for (int col = 0; col < 3; col++)
                        if (row * 3 + col < numbers.length)
                          Expanded(
                            child: Column(
                              children: <Widget>[
                                BankLogo(
                                    key: Key('cell-${numbers[row * 3 + col]}'),
                                    number: numbers[row * 3 + col],
                                    height: 42),
                                const SizedBox(height: 2),
                                Text('${numbers[row * 3 + col]}',
                                    style: const TextStyle(
                                        color: Color(0xFF9CA3AF), fontSize: 11)),
                              ],
                            ),
                          )
                        else
                          const Expanded(child: SizedBox()),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    // images decode off the frame loop, so load them for real before the golden;
    // otherwise every plate renders empty and the test passes while showing nothing.
    await tester.runAsync(() async {
      for (final int n in numbers) {
        await precacheImage(
            AssetImage(kBankLogos[n]!.asset), tester.element(find.byType(Scaffold)));
      }
    });
    await tester.pumpAndSettle();

    // every logo widget must sit fully inside its cell and inside the sheet
    final Rect sheet = Offset.zero & const Size(360, 1180);
    for (final int n in numbers) {
      final Rect cell = tester.getRect(find.byKey(Key('cell-$n')));
      final bool inside = sheet.contains(cell.topLeft) && sheet.contains(cell.bottomRight);
      expect(inside, isTrue, reason: 'logo $n is off the sheet');
      expect(tester.getRect(find.byKey(Key('logo-$n'))).height, greaterThan(4),
          reason: 'logo $n drew at no height');
    }

    await expectLater(find.byType(Scaffold), matchesGoldenFile('shots/logos-sheet-360.png'));
  });
}
