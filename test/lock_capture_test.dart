// لقطة شاشة القفل: الشاشة المحايدة وهي مغطية تطبيق فيه أرقام.
//
// الاسم: shots/lock-screen-dark.png و shots/lock-screen-light.png.
// الصورة المرجعية بتتاخد من أرتيفاكت الـCI بس.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/app_lock.dart';

import 'shot_helper.dart';

Future<void> _loadFont(String path, String family) async {
  final bytes = File(path).readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(
        Future<ByteData>.value(ByteData.view(Uint8List.fromList(bytes).buffer)));
  await loader.load();
}

class _MemoryStore implements LockKeyValueStore {
  final Map<String, String> values = <String, String>{};

  @override
  Future<String?> readMeta(String key) async => values[key];

  @override
  Future<void> writeMeta(String key, String value) async => values[key] = value;
}

class _FakeAuthenticator implements LockAuthenticator {
  _FakeAuthenticator({this.biometrics = false});

  final bool biometrics;

  @override
  Future<LockAvailability> availability() async =>
      LockAvailability(deviceCredential: true, biometrics: biometrics);

  @override
  Future<bool> authenticate({required String reason}) async => true;
}

/// تطبيق وهمي بأرقام حقيقية الشكل: القفل لازم يغطيها كلها.
class _FakeApp extends StatelessWidget {
  const _FakeApp();

  @override
  Widget build(BuildContext context) => Scaffold(
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: const <Widget>[
            SizedBox(height: 40),
            Text('إجمالي رصيدك',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
            SizedBox(height: 8),
            Text('44,209.00 ج.م', style: TextStyle(fontSize: 34)),
            SizedBox(height: 24),
            Text('حساب بنكي · CIB • 4512 — 33,450.00 ج.م'),
            Text('بطاقة ائتمان · NBE • 6520 — 48,759.50 ج.م'),
          ],
        ),
      );
}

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

  Future<void> render(
    WidgetTester tester,
    Brightness brightness, {
    required bool biometrics,
  }) async {
    tester.view.physicalSize = const Size(1080, 2400); // 411 x 914 @2.625
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    final AppLockStore store = AppLockStore(_MemoryStore());
    await store.write(
        const AppLockSettings(enabled: true, timeout: LockTimeout.immediately));
    final AppLockController controller = AppLockController(
      store: store,
      authenticator: _FakeAuthenticator(biometrics: biometrics),
    );
    await controller.load();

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
      builder: (BuildContext context, Widget? child) =>
          AppLockGate(controller: controller, child: child!),
      home: const _FakeApp(),
    ));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 120));
      drainPlatformExceptions(tester);
    }
  }

  testWidgets('capture the lock screen in the dark theme',
      (WidgetTester tester) async {
    await render(tester, Brightness.dark, biometrics: true);
    await captureShot(tester, 'shots/lock-screen-dark.png');
  });

  testWidgets('capture the lock screen in the light theme',
      (WidgetTester tester) async {
    await render(tester, Brightness.light, biometrics: false);
    await captureShot(tester, 'shots/lock-screen-light.png');
  });
}
