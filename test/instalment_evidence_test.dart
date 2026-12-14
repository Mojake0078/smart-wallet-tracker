// لقطة إثبات لمنتقي جهات التقسيط (شكل أورا) في الوضعين — بتتكتب في /downloads
// عشان تتراجع بالعين، ولو المجلد مش موجود (زي على الـCI) بتتكتب في
// test/failures/logos وبتطلع في أرتيفاكت اللقطات. مش golden، فمش بتفشل مع
// اختلاف إصدار Flutter في رندر الخطوط.
//
// بنحمّل خط التطبيق (Alexandria) عشان الأسماء العربية تطلع زي ما المستخدم شايفها،
// مش مربعات فاضية.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/instalment_provider_picker.dart';
import 'package:smart_bank_tracker_egypt/instalment_providers.dart';

/// مجلد الإثبات: /downloads/logos لو ينفع يتكتب فيه، وإلا test/failures/logos.
Directory _evidenceDir() {
  final Directory local = Directory('/downloads/logos');
  try {
    local.createSync(recursive: true);
    return local;
  } on FileSystemException {
    return Directory('test/failures/logos')..createSync(recursive: true);
  }
}

Future<void> _loadFont(String path, String family, {FontWeight? weight}) async {
  final Uint8List bytes = File(path).readAsBytesSync();
  final FontLoader loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    const String dir = 'assets/fonts/alexandria';
    await _loadFont('$dir/Alexandria-Regular.ttf', 'Alexandria');
    await _loadFont('$dir/Alexandria-Medium.ttf', 'Alexandria');
    await _loadFont('$dir/Alexandria-SemiBold.ttf', 'Alexandria');
    await _loadFont('$dir/Alexandria-Bold.ttf', 'Alexandria');
    await _loadFont('$dir/Alexandria-ExtraBold.ttf', 'Alexandria');
  });

  for (final bool dark in <bool>[true, false]) {
    testWidgets('instalment picker sheet ${dark ? 'dark' : 'light'}',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(780, 1040);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);

      // شيت التقسيط في التطبيق بيستخدم توكنز غامقة ثابتة؛ في الوضع الفاتح
      // بنعرضه على أبيض عشان نشوف البلاطات على خلفية فاتحة كمان.
      final Color sheet =
          dark ? const Color(0xFF132024) : const Color(0xFFFFFFFF);
      final Color page =
          dark ? const Color(0xFF0B1315) : const Color(0xFFF8FAFC);
      final Color title =
          dark ? const Color(0xFFF3F6F6) : const Color(0xFF0F172A);

      await tester.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        themeMode: dark ? ThemeMode.dark : ThemeMode.light,
        theme: ThemeData(
            brightness: Brightness.light,
            fontFamily: 'Alexandria',
            cardColor: Colors.white),
        darkTheme: ThemeData(
            brightness: Brightness.dark,
            fontFamily: 'Alexandria',
            cardColor: const Color(0xFF132024)),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            backgroundColor: page,
            body: Align(
              alignment: Alignment.bottomCenter,
              child: Container(
                decoration: BoxDecoration(
                  color: sheet,
                  borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(24)),
                ),
                padding: const EdgeInsets.all(12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('جهة التقسيط',
                        style: TextStyle(
                            fontSize: 13,
                            fontFamily: 'Alexandria',
                            fontWeight: FontWeight.w800,
                            color: title)),
                    const SizedBox(height: 10),
                    InstProviderPicker(
                      providers: const <InstalmentProvider>[],
                      selected: 'فاليو',
                      onPick: (_) {},
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 100));

      final Element ctx = tester.element(find.byType(InstProviderPicker));
      await tester.runAsync(() async {
        for (final InstalmentProvider p in kInstalmentProviders) {
          await precacheImage(AssetImage(p.mark), ctx);
        }
      });
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 200));

      final String out =
          '${_evidenceDir().absolute.path}/inst-ora-${dark ? 'dark' : 'light'}.png';
      // لقطة إثبات مش golden: مفيش مرجع في الريبو (المجلد في .gitignore)، فلو
      // سيبتها على الحالة العادية كل رن على الـCI بيفشل بـ«الصورة مش موجودة».
      // بنكتبها كل مرة زي logo_evidence_test، والمراجعة بالعين من الأرتيفاكت.
      final bool previousAutoUpdate = autoUpdateGoldenFiles;
      autoUpdateGoldenFiles = true;
      try {
        await expectLater(find.byType(MaterialApp),
            matchesGoldenFile(Uri.file(out)));
      } finally {
        autoUpdateGoldenFiles = previousAutoUpdate;
      }
      // ignore: avoid_print
      print('wrote $out');
    });
  }
}
