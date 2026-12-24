// الشيت: رقم كامل يتلزق في خانة الأرقام بيتحوّل لآخر أربع خانات ويتحفظ.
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  testWidgets('رقم كامل في خانة الأرقام بيتحفظ بآخر أربع خانات منه',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    for (final String name in _mockedChannels) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
              MethodChannel(name), (MethodCall call) async => null);
    }
    final app.DatabaseService db = app.DatabaseService.instance;
    await tester.runAsync(() => db.clearAllForTesting());
    await tester.pumpWidget(const app.SmartBankTrackerApp());
    for (var i = 0; i < 9; i++) {
      await tester
          .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
      await tester.pump(const Duration(milliseconds: 150));
      drainPlatformExceptions(tester);
    }

    await tester.scrollUntilVisible(
        find.byKey(const Key('home-add-account')), 300,
        scrollable: find
            .descendant(
                of: find.byKey(const Key('home-list')),
                matching: find.byType(Scrollable))
            .first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('home-add-account')));
    await tester.pump(const Duration(milliseconds: 300));

    final Finder tailInput = find.byKey(const Key('account-tail-input'));
    await tester.ensureVisible(tailInput);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.enterText(tailInput, '01012345678');
    await tester.pump();
    expect(tester.widget<TextField>(tailInput).controller!.text, '01012345678',
        reason: 'الخانة مابقتش بتقص عند أربع خانات');

    await tester.tap(find.byKey(const Key('account-tail-add')));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('5678'), findsWidgets, reason: 'الكتابة المحفوظة آخر أربع');

    final Finder save = find.text('حفظ وتفعيل الربط التلقائي');
    await tester.ensureVisible(save);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(save);
    // الحفظ بينادي _refreshData، وده بيلطق استعلامات قاعدة كل واحدة فيها مؤقت
    // عشرة ثواني. لو الزمن الحقيقي مامشيش مع الوهمي، المؤقتات دي بتفضل معلقة
    // والاختبار بيفشل بعد ما الشجرة بتتقفل.
    await pumpRealTime(tester, rounds: 10, stepMs: 250);

    final List<Map<String, dynamic>> accounts =
        (await tester.runAsync(() => db.getAccounts()))!;
    expect(accounts.length, 1);
    expect(accounts.single['last4'], '5678');
  });
}
