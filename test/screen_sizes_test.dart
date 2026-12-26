// البند ٤٩ في قائمة المتابعة: اختبار أحجام الشاشات 320/360/411dp.
//
// الاختبار بيفتح التطبيق على كل مقاس وبيلف على التبويبات التلاتة. الـoverflow
// في فلاتر بيترمي كـFlutterError، و`drainPlatformExceptions` بيسيب أخطاء
// المنصّات (اللي مش موضوع الاختبار) وبيرمي أي حاجة تانية — فالتست بيفشل
// بالرسالة اللي بتقول أنهي شاشة فاضت على أنهي مقاس.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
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

/// بيدوس على تبويب وبيدي الصفحة وقت تحميل بياناتها.
Future<void> _openTab(WidgetTester tester, String label) async {
  await tester.tap(find.text(label).last);
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 250)),
    );
    await tester.pump(const Duration(milliseconds: 150));
    drainPlatformExceptions(tester);
  }
}

Future<void> _bootAt(
  WidgetTester tester,
  double widthDp,
  double heightDp,
) async {
  // ٢٫٠ نسبة كثافة شائعة على الأجهزة اللي بعرض ٣٢٠–٤١١dp، والمقاس المنطقي
  // هو اللي بيتحسب منه الـlayout.
  const double dpr = 2.0;
  tester.view.devicePixelRatio = dpr;
  tester.view.physicalSize = Size(widthDp * dpr, heightDp * dpr);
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  // الخط الحقيقي (IBM Plex Sans Arabic) مش خط الاختبار المربّع: من غيره أي
  // نص عربي بيقيس عرض مختلف تمامًا، والاختبار بيقول overflow وهو مش موجود.
  setUpAll(loadAlexandria);

  setUpAll(() async {
    for (final String name in _mockedChannels) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            MethodChannel(name),
            (MethodCall call) async => null,
          );
    }
  });

  // أعرض جهاز صغير شائع (٣٢٠dp)، والمتوسط (٣٦٠)، والكبير (٤١١).
  const List<List<double>> sizes = <List<double>>[
    <double>[320, 568],
    <double>[360, 640],
    <double>[411, 731],
  ];

  for (final List<double> size in sizes) {
    final double w = size[0];
    final double h = size[1];
    testWidgets(
      'مقاس ${w.toInt()}x${h.toInt()}dp: التبويبات التلاتة من غير overflow',
      (WidgetTester tester) async {
        await _bootAt(tester, w, h);
        // الفتح نفسه: الرئيسية.
        expect(
          find.byType(BottomNavigationBar),
          findsOneWidget,
          reason: 'التبويبات مش ظاهرة على ${w.toInt()}dp',
        );
        for (final String label in <String>[
          'التحليلات',
          'الإعدادات',
          'الرئيسية',
        ]) {
          await _openTab(tester, label);
          expect(
            find.byType(BottomNavigationBar),
            findsOneWidget,
            reason: 'التبويبات اختفت بعد $label على ${w.toInt()}dp',
          );
        }
      },
    );
  }
}
