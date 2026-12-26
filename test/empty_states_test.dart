// البند ٥١ في قائمة المتابعة: حالات الفراغ.
//
// التطبيق على قاعدة فاضية (أول تشغيل) لازم يقول للمستخدم إن الأرقام دي صفر
// حقيقي — مش شاشة فاضية ولا أرقام من غير تفسير. الاختبار بيفتح التطبيق على
// قاعدة معزولة فاضية وبيلف على التبويبات، وبيمسك نص حالة الفراغ في التحليلات.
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

Future<void> _boot(WidgetTester tester) async {
  tester.view.devicePixelRatio = 2.0;
  tester.view.physicalSize = const Size(360 * 2.0, 640 * 2.0);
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

Future<void> _openTab(WidgetTester tester, String label) async {
  await tester.tap(find.text(label).last);
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump(const Duration(milliseconds: 200));
    drainPlatformExceptions(tester);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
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

  testWidgets('قاعدة فاضية: التحليلات بتقول إن الأرقام صفر حقيقي', (
    WidgetTester tester,
  ) async {
    await _boot(tester);
    await _openTab(tester, 'التحليلات');
    // النص ده هو اللي بيقول للمستخدم إن الصفر مش عطل.
    expect(
      find.textContaining('مفيش حركات مسجّلة في الفترة دي', findRichText: true),
      findsWidgets,
      reason: 'التحليلات على قاعدة فاضية مش بتشرح إن الأرقام صفر حقيقي',
    );
  });

  testWidgets('قاعدة فاضية: الرئيسية بتفتح من غير أرقام وهمية', (
    WidgetTester tester,
  ) async {
    await _boot(tester);
    // الرئيسية على قاعدة فاضية: كارت «تقدر تصرف النهاردة» ما بيعرضش رقم
    // (مفيش حركات، فمفيش صرف يومي) — بيعرض سبب بدل صفر كأنه رصيد حقيقي.
    expect(
      find.byKey(const Key('spend-today-amount')),
      findsNothing,
      reason: 'كارت الصرف اليومي عرض رقم على قاعدة فاضية',
    );
    await _openTab(tester, 'الإعدادات');
    expect(find.byType(BottomNavigationBar), findsOneWidget);
    await _openTab(tester, 'الرئيسية');
    expect(find.byType(BottomNavigationBar), findsOneWidget);
  });
}
