// لقطة منتقي جهات التقسيط: كل جهة بعلامتها على بلاطة، في الوضعين.
//
// الاختبار ده مش زينة: هو المكان الوحيد اللي بنشوف فيه العلامات وهي مركّبة في
// الواجهة اللي المستخدم هيشوفها، مش كملفات لوحدها.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/instalment_provider_picker.dart';
import 'package:smart_bank_tracker_egypt/instalment_providers.dart';

Future<void> _loadFont(String path, String family) async {
  final Uint8List bytes = File(path).readAsBytesSync();
  final FontLoader loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final String flutterRoot = Platform.environment['FLUTTER_ROOT'] ??
        '${Platform.environment['HOME']}/flutter';
    await _loadFont('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf', 'Roboto');
    await _loadFont('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',
        'Roboto');
    await _loadFont(
        '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
        'MaterialIcons');
  });

  for (final bool dark in <bool>[true, false]) {
    testWidgets('instalment provider picker ${dark ? 'dark' : 'light'}',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 640);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        themeMode: dark ? ThemeMode.dark : ThemeMode.light,
        theme: ThemeData(brightness: Brightness.light, cardColor: Colors.white),
        darkTheme:
            ThemeData(brightness: Brightness.dark, cardColor: const Color(0xFF132024)),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            backgroundColor: dark ? const Color(0xFF0B1315) : const Color(0xFFF8FAFC),
            body: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: InstProviderPicker(
                  providers: const <InstalmentProvider>[],
                  selected: 'فاليو',
                  onPick: (_) {},
                ),
              ),
            ),
          ),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 200));

      // الصور بتتحمّل غير متزامن، فبنحضّرها قبل اللقطة.
      final Element ctx = tester.element(find.byType(InstProviderPicker));
      await tester.runAsync(() async {
        for (final InstalmentProvider p in kInstalmentProviders) {
          if (!p.hasMark) continue;
          await precacheImage(AssetImage(p.markLight), ctx);
          if (p.darkMark) await precacheImage(AssetImage(p.markDark), ctx);
        }
      });
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 200));

      await expectLater(find.byType(MaterialApp),
          matchesGoldenFile('shots/inst-providers-${dark ? 'dark' : 'light'}.png'));
    });
  }

  test('every provider with a mark has both files in the bundle', () {
    for (final InstalmentProvider p in kInstalmentProviders) {
      if (!p.hasMark) continue;
      expect(p.markLight, startsWith('assets/instalments/'));
      expect(p.markLight, endsWith('-on-light.png'));
      expect(p.markDark, endsWith('-on-dark.png'));
    }
  });

  test('banks and instalment providers never share a register', () {
    // جهة التقسيط بتتطابق من سجلها، ومفيش بنك اسمه زي جهة تقسيط.
    expect(instalmentProviderFor('فاليو')?.nameEn, 'valU');
    expect(instalmentProviderFor('CIB'), isNull);
  });
}
