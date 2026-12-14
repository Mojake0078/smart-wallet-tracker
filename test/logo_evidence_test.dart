// لقطة إثبات: صفوف الحساب بعلاماتها في الثيمين، بتتكتب في /downloads عشان
// تتراجع بالعين (ولو المجلد مش موجود، زي على الـCI، بتتكتب في
// test/failures/logos وبتطلع في أرتيفاكت اللقطات). مش صورة مرجعية (baseline) —
// مالهاش علاقة بـgoldens، فمش بتفشل مع اختلاف إصدار Flutter في رندر الخطوط.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/bank_directory.dart';
import 'package:smart_bank_tracker_egypt/bank_logo.dart';

/// مجلد الإثبات: /downloads/logos لو ينفع يتكتب فيه (على جهازه)، وإلا
/// test/failures/logos — المجلد اللي الـCI بيرفع محتواه كأرتيفاكت.
Directory _evidenceDir() {
  final Directory local = Directory('/downloads/logos');
  try {
    local.createSync(recursive: true);
    return local;
  } on FileSystemException {
    return Directory('test/failures/logos')..createSync(recursive: true);
  }
}

Future<void> _loadFont(String path, String family) async {
  final Uint8List bytes = File(path).readAsBytesSync();
  final FontLoader loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await _loadFont('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf', 'Roboto');
    await _loadFont('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', 'Roboto');
  });

  for (final bool dark in <bool>[true, false]) {
    testWidgets('account rows ${dark ? 'dark' : 'light'}', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 1500);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        themeMode: dark ? ThemeMode.dark : ThemeMode.light,
        theme: ThemeData(brightness: Brightness.light),
        darkTheme: ThemeData(brightness: Brightness.dark),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            backgroundColor:
                dark ? const Color(0xFF0B1315) : const Color(0xFFF8FAFC),
            body: SafeArea(
              child: GridView.count(
                crossAxisCount: 3,
                padding: const EdgeInsets.all(10),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 0.86,
                children: <Widget>[
                  for (final BankEntry b in kEgyptDirectory)
                    Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        BankLogoBadge(
                          number: b.number,
                          monogram: b.monogram,
                          arabicName: b.nameAr,
                          size: 42,
                          dark: dark,
                        ),
                        const SizedBox(height: 4),
                        Text(b.nameAr,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 8)),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 100));

      final Element ctx = tester.element(find.byType(GridView));
      await tester.runAsync(() async {
        for (final BankEntry b in kEgyptDirectory) {
          final BankLogoAsset? a = kBankLogos[b.number];
          if (a == null) continue;
          await precacheImage(AssetImage(a.assetFor(dark: dark)), ctx);
        }
      });
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 200));

      final bool prev = autoUpdateGoldenFiles;
      autoUpdateGoldenFiles = true;
      try {
        await expectLater(
            find.byType(MaterialApp),
            matchesGoldenFile(
                '${_evidenceDir().absolute.path}/rows-${dark ? 'dark' : 'light'}.png'));
      } finally {
        autoUpdateGoldenFiles = prev;
      }
    });
  }
}
