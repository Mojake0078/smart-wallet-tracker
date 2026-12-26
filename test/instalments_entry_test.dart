// بند ٥٥/قرار صاحب المشروع: صفحة الأقساط لازم تبقى متاحة من غير ما تكون فيه خطة.
//
// الاختبار بيدخل من الاتنين: كارت الرئيسية (الحالة الفاضية) وصف الإعدادات،
// وبيتأكد إن الصفحة نفسها بتفتح.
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
  'smart_wallet/backup_storage',
];

Future<void> _boot(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);
  for (final String name in _mockedChannels) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          MethodChannel(name),
          (MethodCall call) async => null,
        );
  }
  final app.DatabaseService db = app.DatabaseService.instance;
  await tester.runAsync(() => db.clearAllForTesting());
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

  testWidgets('بدون أي خطة: كارت الرئيسية بيفتح صفحة الأقساط', (
    WidgetTester tester,
  ) async {
    await _boot(tester);

    final Finder card = find.byKey(const Key('inst-home-empty'));
    await tester.ensureVisible(card);
    await tester.pump(const Duration(milliseconds: 200));
    expect(
      card,
      findsOneWidget,
      reason: 'من غير خطط مفيش مدخل للأقساط على الرئيسية',
    );

    await tester.tap(card);
    await pumpRealTime(tester, rounds: 10, stepMs: 200);
    drainPlatformExceptions(tester);
    expect(
      find.text('الأقساط النشطة'),
      findsWidgets,
      reason: 'الصفحة ما فتحتش من كارت الرئيسية',
    );
  });

  testWidgets('صف الإعدادات بيفتح صفحة الأقساط كمان', (
    WidgetTester tester,
  ) async {
    await _boot(tester);

    await tester.tap(find.text('الإعدادات').last);
    await pumpRealTime(tester, rounds: 6, stepMs: 200);
    final Finder row = find.byKey(const Key('settings-instalments'));
    await tester.ensureVisible(row);
    await tester.pump(const Duration(milliseconds: 200));
    expect(row, findsOneWidget, reason: 'صف الأقساط مش في الإعدادات');

    await tester.tap(row);
    await pumpRealTime(tester, rounds: 10, stepMs: 200);
    drainPlatformExceptions(tester);
    expect(
      find.text('الأقساط النشطة'),
      findsWidgets,
      reason: 'الصفحة ما فتحتش من الإعدادات',
    );
  }, timeout: const Timeout(Duration(minutes: 4)));
}
