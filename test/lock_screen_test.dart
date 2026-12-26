// شاشة القفل على التطبيق الحقيقي.
//
// اللي بيتحاسب: الأرقام مش بتظهر ولا بتتلمس والتطبيق مقفول، الفتح بيرجّع
// التطبيق، الفشل بيسيبه مقفول، الرجوع بعد المهلة بيقفل تاني، واستيراد
// الرسايل بيكمل شغال والقفل فوقه (القفل بيقفل الواجهة بس).
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/app_lock.dart';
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

/// رسالة المحلّل بيرفضها (OTP): بتفضل في صندوق النظام وبتتحول لقايمة المراجعة.
// رسالة بكلمة حركة (خصم) ومن غير مبلغ يتقرا: المحلّل بيرفضها فبتتسجل في
// قايمة المراجعة. مش كود تحقق، لأن كود التحقق بقى بيترمي قبل القايمة خلاص
// (قايمة الكلمات: «رمز التحقق» مش فلوس).
const String _rejectedBatch =
    '{"sender":"NBE","body":"تم خصم مبلغ من بطاقتك. التفاصيل في تطبيق البنك.","received_at":"2026-12-12T21:00:00.000","parts":1,"source":"sms_receiver"}\n';

class _MemoryStore implements LockKeyValueStore {
  final Map<String, String> values = <String, String>{};

  @override
  Future<String?> readMeta(String key) async => values[key];

  @override
  Future<void> writeMeta(String key, String value) async => values[key] = value;
}

class _FakeAuthenticator implements LockAuthenticator {
  _FakeAuthenticator({
    this.deviceCredential = true,
    this.biometrics = false,
    this.succeeds = true,
  });

  bool deviceCredential;
  bool biometrics;
  bool succeeds;

  @override
  Future<LockAvailability> availability() async => LockAvailability(
    deviceCredential: deviceCredential,
    biometrics: biometrics,
  );

  @override
  Future<bool> authenticate({required String reason}) async => succeeds;
}

void _drain(WidgetTester tester) => drainPlatformExceptions(tester);

Future<void> _boot(WidgetTester tester, Widget app) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(app);
  // الفتح بقى بيقرا عدد الكلمات مع باقي القراءات، فبياخد تكتة زيادة قبل ما
  // يخلص؛ من غير كده الاختبار بيقفل وفيه استعلام لسه شغال (مؤقّت sqflite).
  for (var i = 0; i < 12; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump(const Duration(milliseconds: 150));
    _drain(tester);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late _FakeAuthenticator auth;
  late DateTime now;

  setUp(() {
    auth = _FakeAuthenticator();
    now = DateTime(2026, 12, 12, 21, 0);
    for (final String name in _mockedChannels) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            MethodChannel(name),
            (MethodCall call) async => null,
          );
    }
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('smart_wallet/sms_inbox'),
          (MethodCall call) async {
            switch (call.method) {
              case 'takeInbox':
                return _rejectedBatch;
              case 'ackInbox':
                return true;
              case 'firstInstallTime':
                return DateTime(2026, 12, 1).millisecondsSinceEpoch;
              default:
                return null;
            }
          },
        );
  });

  Future<AppLockController> controller({bool enabled = true}) async {
    final AppLockStore store = AppLockStore(_MemoryStore());
    await store.write(
      AppLockSettings(enabled: enabled, timeout: LockTimeout.immediately),
    );
    final AppLockController c = AppLockController(
      store: store,
      authenticator: auth,
      clock: () => now,
    );
    await c.load();
    return c;
  }

  testWidgets('والتطبيق مقفول: الأرقام مش ظاهرة ومش بتتلمس', (
    WidgetTester tester,
  ) async {
    final AppLockController lock = await controller();
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        theme: harnessTheme(Brightness.dark),
        builder: (BuildContext context, Widget? child) =>
            AppLockGate(controller: lock, child: child!),
        home: const Scaffold(body: Center(child: Text('الرصيد 44,209.00 ج.م'))),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('lock-screen')), findsOneWidget);
    expect(find.text('التطبيق مقفول'), findsOneWidget);
    expect(
      tester
          .widget<IgnorePointer>(find.byKey(const Key('lock-gate-ignore')))
          .ignoring,
      isTrue,
      reason: 'التطبيق اللي تحت الشاشة مش بيتلمس',
    );
    expect(
      tester
          .widget<ExcludeSemantics>(
            find.byKey(const Key('lock-gate-semantics')),
          )
          .excluding,
      isTrue,
      reason: 'قارئ الشاشة ما بيقراش الأرقام',
    );
    // الشاشة المحايدة نفسها مفيش فيها أي مبلغ.
    expect(
      find.descendant(
        of: find.byKey(const Key('lock-screen')),
        matching: find.textContaining('ج.م'),
      ),
      findsNothing,
    );
  });

  testWidgets('الفتح بيرجّع التطبيق، والفشل بيسيبه مقفول', (
    WidgetTester tester,
  ) async {
    final AppLockController lock = await controller();
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        builder: (BuildContext context, Widget? child) =>
            AppLockGate(controller: lock, child: child!),
        home: const Scaffold(body: Center(child: Text('الرصيد 44,209.00 ج.م'))),
      ),
    );
    await tester.pumpAndSettle();

    auth.succeeds = false;
    await tester.tap(find.byKey(const Key('lock-unlock')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('lock-screen')), findsOneWidget);
    expect(find.byKey(const Key('lock-error')), findsOneWidget);

    auth.succeeds = true;
    await tester.tap(find.byKey(const Key('lock-unlock')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('lock-screen')), findsNothing);
    expect(find.text('الرصيد 44,209.00 ج.م'), findsOneWidget);
  });

  testWidgets('الرجوع بعد المهلة بيقفل تاني', (WidgetTester tester) async {
    final AppLockStore store = AppLockStore(_MemoryStore());
    await store.write(
      const AppLockSettings(enabled: true, timeout: LockTimeout.fiveMinutes),
    );
    final AppLockController lock = AppLockController(
      store: store,
      authenticator: auth,
      clock: () => now,
    );
    await lock.load();
    await lock.unlock();

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        builder: (BuildContext context, Widget? child) =>
            AppLockGate(controller: lock, child: child!),
        home: const Scaffold(body: Center(child: Text('الرصيد'))),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('lock-screen')), findsNothing);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    now = now.add(const Duration(minutes: 6));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('lock-screen')), findsOneWidget);
  });

  testWidgets('القفل فوق التطبيق الحقيقي: الرسايل بتتستورد وهو مقفول', (
    WidgetTester tester,
  ) async {
    final AppLockController lock = await controller();
    await _boot(tester, app.SmartBankTrackerApp(lockController: lock));

    expect(find.byKey(const Key('lock-screen')), findsOneWidget);

    final int pending =
        await tester.runAsync(
          () => app.DatabaseService.instance.pendingReviewCount(),
        ) ??
        -1;
    expect(
      pending,
      1,
      reason:
          'الرسالة اللي المحلّل رفضها اتسجلت في القايمة رغم إن التطبيق مقفول',
    );

    // الفتح بيرجّع الشاشة الحقيقية.
    await tester.tap(find.byKey(const Key('lock-unlock')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('lock-screen')), findsNothing);
    expect(find.byType(BottomNavigationBar), findsOneWidget);
  });

  testWidgets('صف القفل بيقول إن البصمة مش متاحة بدل ما يفشل في السكوت', (
    WidgetTester tester,
  ) async {
    final AppLockController lock = await controller();
    await _boot(tester, app.SmartBankTrackerApp(lockController: lock));
    await tester.tap(find.byKey(const Key('lock-unlock')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('الإعدادات').last);
    await tester.pumpAndSettle();

    // بنسحب لحد ما الصف يبان: القايمة بتطول مع كل صف جديد، وعدد السحبات
    // المحسوب بيبقى غلط أول ما حد يزوّد صف فوقه.
    // القايمة معلمة بمفتاح، والScrollable جواها هو اللي بيتسحب. بنسحب لحد ما
    // الصف يبان فعلًا: القايمة بتطول مع كل صف جديد، فعدد سحبات محسوب بيبقى
    // غلط أول ما حد يزوّد صف فوقه.
    final Finder settingsScroll = find
        .descendant(
          of: find.byKey(const Key('settings-list')),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.byKey(const Key('settings-app-lock')),
      200,
      scrollable: settingsScroll,
    );
    await tester.pumpAndSettle();

    // صف النسخة الاحتياطية تحت القفل بيقرا القاعدة أول ما يتبني. لو الشجرة
    // اتقفلت والقراءة لسه شغّالة، sqflite بيسيب مؤقّت ١٠ ثواني شغّال،
    // والاختبار بيسقط على «Timer is still pending» مش على اللي بيثبته.
    // فبنستنى القراءة تخلص — «بيتحمّل…» يختفي — قبل ما نكمل.
    for (
      var i = 0;
      i < 30 && find.text('بيتحمّل…').evaluate().isNotEmpty;
      i++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
    }

    expect(find.byKey(const Key('settings-app-lock')), findsOneWidget);
    expect(
      find.text('مفعّل — رقم سر الجهاز بس (مفيش بصمة على الجهاز)'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('settings-lock-timeout')), findsOneWidget);

    // الدوران على الطابور كل ٥ ثواني ممكن يكون بدأ استيراد قبل ما الشجرة
    // تتمسح. المؤقّت بتاع البوّابة بيتقفل في dispose، لكن قراءة القاعدة اللي
    // شغّالة ساعتها بتحمل مؤقّت مهلة بتاعها، وflutter_test بيعدّه تسريب.
    // فبنستنى الشغل اللي بدأ يخلص قبل ما الاختبار يقفل، زي ما _boot بيعمل.
    // السحب لحد الصف بيدخّل صفوف جديدة في الشجرة (النسخة الاحتياطية وغيرها)،
    // وكل صف بيقرا القاعدة أول ما يتبني. بنستنى القراءة تخلص قبل ما الشجرة
    // تتمسح، وإلا sqflite بيسيب مؤقّت مهلة وflutter_test بيعدّه تسريب.
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 400)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  });
}
