// إذن قراءة الرسايل من برّه: التطبيق الحقيقي، وقراراته.
//
// الملف ده بيغطي الغلطة اللي المستخدم شافها: التطبيق ماكانش بيطلب الإذن،
// فالمستقبل مابيشتغلش والمزامنة بتسكت. الاختبارات بتشتغل على التطبيق نفسه
// (مش على الويدجت لوحده) عشان تتأكد إن الصف والحوار بيطلعوا في الوقت الصح.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:smart_bank_tracker_egypt/sms_permission.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_isolation.dart';

const List<String> _mockedChannels = <String>[
  'x-slayer/notifications_channel',
  'x-slayer/notifications_event',
  'flutter.baseflow.com/permissions/methods',
  'dev.fluttercommunity.plus/connectivity',
  'dev.fluttercommunity.plus/connectivity_status',
  'dev.fluttercommunity.plus/connectivity_plus',
  'flutter_sms_inbox',
  'smart_wallet/sms_inbox',
  'smart_wallet/sms_inbox_events',
];

PermissionStatus _statusOf(SmsAccess access) {
  switch (access) {
    case SmsAccess.granted:
      return PermissionStatus.granted;
    case SmsAccess.denied:
      return PermissionStatus.denied;
    case SmsAccess.permanentlyDenied:
      return PermissionStatus.permanentlyDenied;
    case SmsAccess.unknown:
      // منصة مابتردّش: نفس اللي بيحصل على قناة صلاحيات غايبة.
      throw StateError('no permission channel');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late List<String> calls;

  /// الحالة اللي النظام بيرجّعها دلوقتي.
  late SmsAccess current;

  /// اللي المستخدم بيختاره في حوار النظام لما يتطلب.
  late SmsAccess answer;

  setUp(() {
    calls = <String>[];
    current = SmsAccess.denied;
    answer = SmsAccess.granted;
    SmsAccessGateway.status = () async {
      calls.add('status');
      return _statusOf(current);
    };
    SmsAccessGateway.request = () async {
      calls.add('request');
      current = answer;
      return _statusOf(answer);
    };
    SmsAccessGateway.openSettings = () async {
      calls.add('settings');
      return true;
    };
  });

  tearDown(SmsAccessGateway.reset);

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('smart_wallet/sms_inbox'),
      (MethodCall call) async => null,
    );
    for (final String name in _mockedChannels) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
              MethodChannel(name), (MethodCall call) async => null);
    }
  });

  Future<void> settle(WidgetTester tester, {int rounds = 14}) async {
    for (var i = 0; i < rounds; i++) {
      await tester
          .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> pumpApp(WidgetTester tester, {bool asked = false}) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await app.DatabaseService.useInMemoryDatabaseForTesting();
      if (asked) {
        await app.DatabaseService.instance.writeMeta(kSmsAccessAskedKey, '1');
      }
    });
    await tester.pumpWidget(const app.SmartBankTrackerApp());
    await settle(tester);
  }

  int requestCount() => calls.where((String c) => c == 'request').length;

  testWidgets('first launch asks once and says what the permission is for',
      (WidgetTester tester) async {
    await pumpApp(tester);

    expect(find.byKey(const Key('sms-access-dialog')), findsOneWidget);
    expect(find.text(SmsAccessText.dialogTitle), findsOneWidget);
    expect(find.text(SmsAccessText.dialogBody), findsOneWidget);
    expect(find.text(SmsAccessText.allow), findsOneWidget);
    expect(find.text(SmsAccessText.notNow), findsOneWidget);
    // الحوار قبل أي طلب: المستخدم بيقرا السبب الأول.
    expect(requestCount(), 0);
  });

  testWidgets('«not now» asks nothing, is remembered, and leaves the row',
      (WidgetTester tester) async {
    await pumpApp(tester);

    await tester.tap(find.byKey(const Key('sms-access-not-now')));
    await settle(tester, rounds: 6);

    expect(find.byKey(const Key('sms-access-dialog')), findsNothing);
    expect(requestCount(), 0, reason: '«مش دلوقتي» مش طلب');
    final String? flag = await tester.runAsync<String?>(
        () => app.DatabaseService.instance.readMeta(kSmsAccessAskedKey));
    expect(flag, '1', reason: 'العلامة بتتكتب عشان مافيش سؤال تاني');
    expect(find.byKey(const Key('sms-access-row')), findsOneWidget,
        reason: 'الصف بيفضل، هو الطريق الوحيد بعد الرفض');
  });

  testWidgets('a later launch does not ask again, but the row is still there',
      (WidgetTester tester) async {
    await pumpApp(tester, asked: true);

    expect(find.byKey(const Key('sms-access-dialog')), findsNothing);
    expect(find.byKey(const Key('sms-access-row')), findsOneWidget);
  });

  testWidgets('«allow» requests once, and the row goes away when it lands',
      (WidgetTester tester) async {
    answer = SmsAccess.granted;
    await pumpApp(tester);

    await tester.tap(find.byKey(const Key('sms-access-allow')));
    await settle(tester);

    expect(requestCount(), 1, reason: 'طلب واحد، مش طلب في كل تحميل');
    expect(find.byKey(const Key('sms-access-row')), findsNothing);
    expect(find.text(SmsAccessText.trackingActive), findsOneWidget,
        reason: 'الشريحة بقت صادقة بعد ما الإذن اتفعّل');
    expect(find.text(SmsAccessText.grantedSnack), findsOneWidget);
  });

  testWidgets('still denied after asking: the row stays and says so',
      (WidgetTester tester) async {
    answer = SmsAccess.denied;
    await pumpApp(tester);

    await tester.tap(find.byKey(const Key('sms-access-allow')));
    await settle(tester);

    expect(requestCount(), 1);
    expect(find.byKey(const Key('sms-access-row')), findsOneWidget);
    expect(find.text(SmsAccessText.rowTitleDenied), findsOneWidget);
    expect(find.text(SmsAccessText.stillDenied), findsOneWidget);
    expect(find.text(SmsAccessText.trackingPaused), findsOneWidget);
  });

  testWidgets('blocked for good: the row gives the settings path, not a request',
      (WidgetTester tester) async {
    current = SmsAccess.permanentlyDenied;
    await pumpApp(tester, asked: true);

    expect(find.text(SmsAccessText.rowTitleBlocked), findsOneWidget);
    expect(find.text(SmsAccessText.rowBodyBlocked), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('sms-access-row')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('sms-access-row')));
    await settle(tester, rounds: 6);

    expect(calls.contains('settings'), isTrue);
    expect(requestCount(), 0,
        reason: 'الطلب مابيظهرش لما الإذن مرفوض نهائياً');
  });

  testWidgets('tapping the row when it can still be asked requests again',
      (WidgetTester tester) async {
    answer = SmsAccess.granted;
    await pumpApp(tester, asked: true);

    expect(find.byKey(const Key('sms-access-row')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('sms-access-row')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('sms-access-row')));
    await settle(tester);

    expect(requestCount(), 1);
    expect(find.byKey(const Key('sms-access-row')), findsNothing);
  });

  testWidgets('the empty list says the messages are not being read',
      (WidgetTester tester) async {
    await pumpApp(tester, asked: true);

    final Finder empty = find.text(SmsAccessText.emptyNoPermission);
    await tester.dragUntilVisible(
      empty,
      find.byType(ListView).first,
      const Offset(0, -220),
    );
    expect(empty, findsOneWidget);
    expect(
        find.text(
            'لا توجد معاملات مسجّلة بعد. ستظهر هنا معاملاتك بعد استيراد رسائل البنك.'),
        findsNothing,
        reason: 'الفاضي وإحنا مش بنقرا مش زي الفاضي في أسبوع هادي');
  });

  testWidgets('granted: no dialog, no row, and the chip says active',
      (WidgetTester tester) async {
    current = SmsAccess.granted;
    await pumpApp(tester);

    expect(find.byKey(const Key('sms-access-dialog')), findsNothing);
    expect(find.byKey(const Key('sms-access-row')), findsNothing);
    expect(find.text(SmsAccessText.trackingActive), findsOneWidget);
  });

  testWidgets('a platform that cannot answer is not nagged', (WidgetTester tester) async {
    current = SmsAccess.unknown;
    await pumpApp(tester);

    expect(find.byKey(const Key('sms-access-dialog')), findsNothing);
    expect(find.byKey(const Key('sms-access-row')), findsNothing);
    expect(requestCount(), 0);
  });
}
