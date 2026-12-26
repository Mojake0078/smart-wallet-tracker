// بند ٣٩ — التنقل وأدوات الاختبار.
//
// اللي بيتأكد على التطبيق الكامل:
//  - التلات وجهات موجودة في الشريط، وكل واحدة بتفتح بشريطها: التحليلات فيها
//    مدخل الميزانيات، الرئيسية فيها إضافة الحساب، الإعدادات فيها القايمة.
//  - أدوات الاختبار في بناء الاختبار موجودة في الإعدادات (القايمة اليدوية
//    والمُحاكي)، وفتح المُحاكي بيفتح شاشته فعلًا.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/build_flags.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../db_isolation.dart';
import '../shot_helper.dart';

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

Future<void> _settle(WidgetTester tester, {int frames = 8}) async {
  for (var i = 0; i < frames; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 250)),
    );
    await tester.pump(const Duration(milliseconds: 120));
    drainPlatformExceptions(tester);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  final app.DatabaseService db = app.DatabaseService.instance;

  setUpAll(() {
    for (final String name in _mockedChannels) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            MethodChannel(name),
            (MethodCall call) async => null,
          );
    }
  });

  testWidgets('التلات وجهات، وكل واحدة بتفتح بشريطها', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    await tester.runAsync(() => db.clearAllForTesting());
    await tester.pumpWidget(const app.SmartBankTrackerApp());
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 150)),
    );
    await _settle(tester, frames: 9);

    // التلات وجهات موجودة.
    for (final String label in <String>['الرئيسية', 'التحليلات', 'الإعدادات']) {
      expect(find.text(label), findsWidgets, reason: 'وجهة $label موجودة');
    }

    // الرئيسية: مدخل إضافة حساب.
    expect(find.text('إضافة حساب أو بطاقة بنكية'), findsWidgets);

    // التحليلات: مدخل الميزانيات.
    await tester.tap(find.text('التحليلات').last);
    await _settle(tester, frames: 5);
    expect(find.byKey(const Key('analytics-open-budgets')), findsOneWidget);

    // الإعدادات: القايمة نفسها.
    await tester.tap(find.text('الإعدادات').last);
    await _settle(tester, frames: 5);
    expect(find.byKey(const Key('settings-list')), findsOneWidget);
  });

  testWidgets('أدوات الاختبار في الإعدادات بتفتح المُحاكي', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    expect(
      kShowTestMenu,
      isTrue,
      reason: 'بناء الاختبار بيشيل علم أدوات الاختبار',
    );

    await tester.runAsync(() => db.clearAllForTesting());
    await tester.pumpWidget(const app.SmartBankTrackerApp());
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 150)),
    );
    await _settle(tester, frames: 9);

    await tester.tap(find.text('الإعدادات').last);
    await _settle(tester, frames: 5);

    final Finder simulator = find.byKey(const Key('settings-simulator'));
    // قايمة الإعدادات طويلة، والصفوف اللي تحت مش بتتبني غير لما تتدخل الشاشة،
    // فبننزل للصف الأول وبعدين نتأكد إنه موجود.
    await tester.scrollUntilVisible(
      simulator,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    expect(
      simulator,
      findsOneWidget,
      reason: 'صف المُحاكي ظاهر في بناء الاختبار',
    );
    expect(
      find.byKey(const Key('settings-test-list')),
      findsOneWidget,
      reason: 'قائمة الاختبار اليدوي ظاهرة',
    );

    await tester.tap(simulator);
    await _settle(tester, frames: 4);
    expect(
      find.text('مُحاكي الرسائل البنكية'),
      findsWidgets,
      reason: 'دوسة الصف بتفتح شاشة المُحاكي',
    );
  });
}
