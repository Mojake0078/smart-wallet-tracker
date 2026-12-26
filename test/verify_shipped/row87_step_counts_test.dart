// بند ٨٧ — عدد الخطوات وسهولة الاستخدام.
//
// اللي بيتأكد: كل طريق من الرئيسية لشاشة مهمة بياخد عدد دوسات ثابت ومحدد،
// والاختبار بيفشل لو الطريق بقى أطول (أو أقصر) من كده. كل طريق في اختبار
// لوحده على تطبيق مفتوح من الأول، فالعدّ مابيتأثرش برجوع من شاشة.
//   - كل العمليات: دوسة واحدة من الرئيسية.
//   - الميزانيات: دوسة على «التحليلات» + دوسة على مدخل الميزانيات.
//   - الاشتراكات: دوسة على «التحليلات» + دوسة على مدخل الاشتراكات.
//   - التقرير الشهري: دوسة على «الإعدادات» + دوسة على صف التقرير.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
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

Future<void> _settle(WidgetTester tester, {int frames = 6}) async {
  for (var i = 0; i < frames; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 220)),
    );
    await tester.pump(const Duration(milliseconds: 110));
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

  Future<void> boot(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    await tester.runAsync(() => db.clearAllForTesting());
    await tester.pumpWidget(const app.SmartBankTrackerApp());
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 150)),
    );
    await _settle(tester, frames: 9);
  }

  testWidgets('كل العمليات: دوسة واحدة من الرئيسية', (
    WidgetTester tester,
  ) async {
    await boot(tester);
    // زر «الكل» بيفضل دوسة واحدة، بس مكانه في الصفحة بيتغيّر مع أي كارت جديد
    // فوقه، فبنوصله بالتمرير بدل ما نفترض إنه ظاهر في أول شاشة. التمرير مش
    // خطوة تنقّل: الخطوة لسه دوسة واحدة على الزر.
    final Finder openAll = find.byKey(const Key('tx-open-all'));
    if (openAll.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        openAll,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await _settle(tester, frames: 2);
    }
    // «موجود في الشجرة» مش معناها «ظاهر». الزر بيتبني قبل ما يبان (cacheExtent)،
    // وعلى شاشة 411×914 بيفضل تحت البار السفلي، فالدوس بيروح للبار. بنقرّبه
    // الأول؛ التمرير مش خطوة تنقّل، الخطوة لسه دوسة واحدة على الزر.
    await tester.ensureVisible(openAll);
    await tester.pumpAndSettle();
    await tester.tap(openAll);
    await _settle(tester, frames: 4);
    expect(
      find.byKey(const Key('tx-list')).evaluate().isNotEmpty ||
          find.byKey(const Key('tx-empty')).evaluate().isNotEmpty,
      isTrue,
      reason: 'شاشة كل العمليات اتفتحت بدوسة واحدة',
    );
  });

  testWidgets('الميزانيات: دوستين', (WidgetTester tester) async {
    await boot(tester);
    await tester.tap(find.text('التحليلات').last);
    await _settle(tester, frames: 4);
    await tester.tap(find.byKey(const Key('analytics-open-budgets')));
    await _settle(tester, frames: 4);
    // شاشة الميزانيات بقت شاشة مسار الميزانيات (2.0.0) بعنوانها الجديد.
    expect(
      find.text('الميزانيات والأهداف'),
      findsWidgets,
      reason: 'الميزانيات بدوستين: تبويب التحليلات ثم المدخل',
    );
  });

  testWidgets('الاشتراكات: دوستين', (WidgetTester tester) async {
    await boot(tester);
    await tester.tap(find.text('التحليلات').last);
    await _settle(tester, frames: 4);
    await tester.tap(find.byKey(const Key('analytics-open-subscriptions')));
    await _settle(tester, frames: 4);
    expect(
      find.textContaining('اشتراك'),
      findsWidgets,
      reason: 'شاشة الاشتراكات بدوستين',
    );
  });

  testWidgets('التقرير الشهري: دوستين', (WidgetTester tester) async {
    await boot(tester);
    await tester.tap(find.text('الإعدادات').last);
    await _settle(tester, frames: 4);
    final Finder reportRow = find.byKey(const Key('settings-monthly-report'));
    await tester.scrollUntilVisible(
      reportRow,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(reportRow);
    await _settle(tester, frames: 5);
    expect(
      find.byKey(const Key('report-month-label')),
      findsOneWidget,
      reason: 'التقرير الشهري بدوستين: تبويب الإعدادات ثم صف التقرير',
    );
  });
}
