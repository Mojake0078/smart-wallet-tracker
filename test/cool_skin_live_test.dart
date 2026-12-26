// الثيم الفاتح البارد على التطبيق الحقيقي (مش على الثيم لوحده).
//
// الاختبار ده اتولد من فشل حقيقي في رن المصفوفة: `kCoolSkin.value = true` كان
// بيغيّر القيمة ومفيش حاجة بتسمعها، فالشاشة فضلت على الفاتح الدافئ والـ٢٨
// لقطة طلعت ٦ منها مكرّرة (light == cool). الاختبار بيدوس القيمة زي ما
// الـharness بيعمل بالظبط، وبيتأكد إن الخلفية اتغيّرت فعلاً.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/app_theme.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_isolation.dart';
import 'shot_helper.dart';

const List<String> _mockedChannels = <String>[
  'x-slayer/notifications_channel',
  'x-slayer/notifications_event',
  'flutter.baseflow.com/permissions/methods',
  'dev.fluttercommunity.plus/connectivity',
  'dev.fluttercommunity.plus/connectivity_status',
  'dev.fluttercommunity.plus/connectivity_plus',
  'flutter_sms_inbox',
  'smart_wallet/sms_inbox_events',
];

Future<void> _boot(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const app.SmartBankTrackerApp());
  for (var i = 0; i < 9; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 400)),
    );
    await tester.pump(const Duration(milliseconds: 150));
    drainPlatformExceptions(tester);
  }
}

/// لون خلفية الصفحة اللي التطبيق بيرسمها دلوقتي.
Color _page(WidgetTester tester) {
  final MaterialApp materialApp = tester.widget<MaterialApp>(
    find.byType(MaterialApp),
  );
  final ThemeData theme = materialApp.theme!;
  return theme.scaffoldBackgroundColor;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  setUpAll(() async {
    for (final String name in _mockedChannels) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            MethodChannel(name),
            (MethodCall call) async => null,
          );
    }
  });

  tearDown(() {
    kNavySkin.value = false;
    kCoolSkin.value = false;
  });

  testWidgets('تشغيل الفاتح البارد بيغيّر خلفية التطبيق فورًا', (
    WidgetTester tester,
  ) async {
    await _boot(tester);
    expect(
      _page(tester),
      AppTheme.lightBackground,
      reason: 'البداية لازم تكون الفاتح الدافئ',
    );

    // نفس اللي الـharness بيعمله بالظبط: القيمة المعلنة، من غير أي دوسة.
    kCoolSkin.value = true;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(
      _page(tester),
      AppTheme.coolBackground,
      reason:
          'kCoolSkin اتغيّر ومفيش إعادة رسم — ده الفشل اللي المصفوفة '
          'مسكته (light == cool)',
    );
  });

  testWidgets('التبديل بين الثيمات الأربعة بيوصل للشاشة', (
    WidgetTester tester,
  ) async {
    await _boot(tester);

    // غامق
    kNavySkin.value = false;
    await tester.pump();
    expect(_page(tester), AppTheme.lightBackground);

    // كحلي
    kNavySkin.value = true;
    await tester.pump();
    final ThemeData navy = tester
        .widget<MaterialApp>(find.byType(MaterialApp))
        .darkTheme!;
    expect(navy.scaffoldBackgroundColor, NavyPalette.page);

    // بارد: لازم الكحلي يتقفل الأول زي ما الإعدادات بتعمل
    kNavySkin.value = false;
    kCoolSkin.value = true;
    await tester.pump();
    expect(_page(tester), AppTheme.coolBackground);

    // ورجوع للدافئ
    kCoolSkin.value = false;
    await tester.pump();
    expect(_page(tester), AppTheme.lightBackground);
  });
}
