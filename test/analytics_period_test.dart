// شريط الفترة في التحليلات: الافتراضي شهر، والقايمة بتعرض الست فترات ورقم كل
// واحدة، والهيدر والحلقة والترتيب بيتحركوا مع الاختيار.
//
// الساعة مثبّتة (debugAnalyticsNow) على 14 ديسمبر 2026، الاثنين، عشان «أمس»
// و«هذا الأسبوع» يبقوا معروفين مهما كان اليوم اللي الاختبار شغال فيه.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/analytics_range.dart';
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
  'smart_wallet/sms_inbox',
];

final DateTime _now = DateTime(2026, 12, 14, 18, 30);

void _drain(WidgetTester tester) => drainPlatformExceptions(tester);

/// بيستورد رسالة، وبعدين بيحط تاريخها بالظبط.
///
/// `processIncomingSms` بيسجّل وقت الاستيراد، والفترات بتتحسب من وقت الحركة،
/// فمن غير التثبيت ده كل الصفوف هتبقى «اليوم» ومفيش فترة تانية هتتجرّب.
Future<void> _importAt(WidgetTester tester, app.DatabaseService db, String sms,
    DateTime when) async {
  await tester.runAsync(() async {
    expect(await db.processIncomingSms('CIB', sms), isTrue,
        reason: 'الرسالة مااتقريتش: $sms');
    final raw = await db.database;
    await raw.rawUpdate(
      'UPDATE transactions SET received_at = ?, created_at = ? '
      'WHERE id = (SELECT MAX(id) FROM transactions)',
      <Object?>[when.toIso8601String(), when.toIso8601String()],
    );
  });
}

String _debit(double amount, String merchant, String day, String time) =>
    'Your Credit Card ending with 6520 was used for EGP $amount at $merchant '
    'on $day $time. Available credit limit is EGP 50,000.00.';

Future<void> _seed(WidgetTester tester, app.DatabaseService db) async {
  await tester.runAsync(() async {
    await db.clearAllForTesting();
    await db.addAccount(
        bankName: 'البنك التجاري الدولي - CIB',
        accountType: 'credit_card',
        last4: '6520',
        initialBalance: 50000);
  });
  // اليوم: 1000 مصروف + 5000 دخل + 200 استرداد.
  await _importAt(tester, db, _debit(1000, 'CARREFOUR', '14-DEC-2026', '10:00'),
      DateTime(2026, 12, 14, 10));
  await _importAt(
      tester,
      db,
      'Your account was credited with EGP 5,000.00 salary on 14-DEC-2026 11:00. '
          'Available credit limit is EGP 54,000.00.',
      DateTime(2026, 12, 14, 11));
  await _importAt(
      tester,
      db,
      'Your Credit Card ending with 6520 was refunded EGP 200.00 from CARREFOUR '
          'on 14-DEC-2026 12:00. Available credit limit is EGP 54,200.00.',
      DateTime(2026, 12, 14, 12));
  // هذا الأسبوع (بيبدأ السبت 12): 300، وأمس (13) فاضي.
  await _importAt(tester, db, _debit(300, 'AMAZON', '12-DEC-2026', '09:00'),
      DateTime(2026, 12, 12, 9));
  // الشهر الماضي: 900.
  await _importAt(tester, db, _debit(900, 'IKEA', '20-NOV-2026', '09:00'),
      DateTime(2026, 11, 20, 9));
}

Future<void> _boot(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const app.SmartBankTrackerApp());
  for (var i = 0; i < 9; i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
    await tester.pump(const Duration(milliseconds: 150));
    _drain(tester);
  }
}

Future<void> _openAnalytics(WidgetTester tester) async {
  await tester.tap(find.text('التحليلات').last);
  await pumpRealTime(tester);
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 150));
    _drain(tester);
  }
}

Future<void> _openSheet(WidgetTester tester) async {
  await tester.drag(
      find.byKey(const Key('analytics-list')), const Offset(0, 3000));
  await tester.pump();
  await tester.ensureVisible(find.byKey(const Key('analytics-period-bar')));
  await tester.pump();
  await tester.tap(find.byKey(const Key('analytics-period-bar')));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  _drain(tester);
}

Future<void> _pick(WidgetTester tester, AnalyticsRange range) async {
  await _openSheet(tester);
  await tester.tap(find.byKey(Key('analytics-period-${range.name}')));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await pumpRealTime(tester, rounds: 4);
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 150));
    _drain(tester);
  }
}

String _money(String sign, String number) => '$sign$number ج.م';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  setUpAll(() async {
    for (final String name in _mockedChannels) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
              MethodChannel(name), (MethodCall call) async => null);
    }
  });

  setUp(() => debugAnalyticsNow = _now);
  tearDown(() => debugAnalyticsNow = null);

  testWidgets('الفترة الافتراضية شهر، والقايمة بتحرّك الهيدر',
      (WidgetTester tester) async {
    final db = app.DatabaseService.instance;
    await tester.runAsync(() => app.DatabaseService.useInMemoryDatabaseForTesting());
    await _seed(tester, db);
    await _boot(tester);
    await _openAnalytics(tester);

    // الافتراضي هو نفسه اللي الشاشة كانت بتعرضه قبل الاختيار: الشهر الحالي.
    expect(
        tester.widget<Text>(find.byKey(const Key('analytics-period-label'))).data,
        'هذا الشهر');
    // ديسمبر: دخل 5000، مصروف 1300، استرداد 200، الصافي 3900.
    expect(find.text(_money('+', '5,000')), findsOneWidget);
    expect(find.text(_money('-', '1,300')), findsOneWidget);
    expect(find.text(_money('+', '200')), findsOneWidget);
    expect(find.text(_money('+', '3,900')), findsOneWidget);
    // التحميل خلص: مفيش مؤشر لودنج في التحليلات.
    expect(find.byType(CircularProgressIndicator), findsNothing);
    // كارت الميزانيات شهري، والسطر اللي بيقول كده ظاهر جنبه.
    await tester.scrollUntilVisible(
        find.byKey(const Key('analytics-planning-note')), 300,
        scrollable: find
            .descendant(
                of: find.byKey(const Key('analytics-list')),
                matching: find.byType(Scrollable))
            .first);
    await tester.pump();
    expect(find.byKey(const Key('analytics-planning-note')), findsOneWidget);
    expect(find.text('شهري، مش بيتأثر بالفترة المختارة فوق.'), findsOneWidget);

    // القايمة: ست فترات، وكل واحدة جنبها رقمها.
    await _openSheet(tester);
    for (final AnalyticsRange r in AnalyticsRange.values) {
      expect(find.byKey(Key('analytics-period-${r.name}')), findsOneWidget,
          reason: 'الفترة ${r.labelAr} مش في القايمة');
    }
    // اليوم: 5000 دخل − 1000 مصروف + 200 استرداد.
    expect(find.text(_money('+', '4,200')), findsOneWidget);
    // أمس فاضي: صفر من غير إشارة، ومكتوب جنبه إن مفيش حركات.
    expect(find.text('0 ج.م'), findsWidgets);
    // فترتين فاضيتين في القايمة: أمس، والأسبوع اللي فات (5–11 ديسمبر).
    expect(find.textContaining('مفيش حركات'), findsNWidgets(2));
    // الشهر الماضي: 900 مصروف بس.
    expect(find.text(_money('-', '900')), findsOneWidget);
    // قفل القايمة من غير اختيار مابيغيّرش حاجة.
    await tester.tapAt(const Offset(20, 20));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(
        tester.widget<Text>(find.byKey(const Key('analytics-period-label'))).data,
        'هذا الشهر');

    // «اليوم»: الهيدر والترتيب بيمشوا مع الفترة.
    await _pick(tester, AnalyticsRange.today);
    expect(
        tester.widget<Text>(find.byKey(const Key('analytics-period-label'))).data,
        'اليوم');
    expect(find.text(_money('+', '5,000')), findsOneWidget);
    expect(find.text(_money('-', '1,000')), findsOneWidget);
    expect(find.text(_money('+', '4,200')), findsOneWidget);
    // السطر تحت العنوان بيقول الفترة، عشان الرقم اللي تحت يبقى مفهوم.
    await tester.scrollUntilVisible(
        find.byKey(const Key('analytics-spend-subtitle')), 300,
        scrollable: find
            .descendant(
                of: find.byKey(const Key('analytics-list')),
                matching: find.byType(Scrollable))
            .first);
    await tester.pump();
    expect(find.textContaining('اليوم — توزيع إجمالي الخصومات'), findsOneWidget);

    // «هذا الأسبوع» من السبت 12: 1000 + 300 مصروف.
    await _pick(tester, AnalyticsRange.thisWeek);
    expect(find.text(_money('-', '1,300')), findsOneWidget);
    expect(find.text(_money('+', '3,900')), findsOneWidget);

    // «أمس» فاضي: أصفار حقيقية وسطر بيقول كده، مش لودنج ومش «—».
    await _pick(tester, AnalyticsRange.yesterday);
    expect(find.byKey(const Key('analytics-period-empty')), findsOneWidget);
    expect(find.textContaining('مفيش حركات مسجّلة في الفترة دي'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('—'), findsNothing);
    // تلات خانات في الهيدر (دخل، مصروف، الصافي) كلها صفر، وسطر الاسترداد
    // متخبّي لأن الاسترداد صفر.
    expect(find.text('0 ج.م'), findsAtLeastNWidgets(3));

    // الشهر الماضي: مصروف من غير دخل، فالصافي سالب.
    await _pick(tester, AnalyticsRange.lastMonth);
    expect(find.text(_money('-', '900')), findsNWidgets(2));
    expect(find.byKey(const Key('analytics-period-empty')), findsNothing);
    expect(
        tester.widget<Text>(find.byKey(const Key('analytics-period-label'))).data,
        'الشهر الماضي');

    // مقارنة الشهور لسه في آخر الصفحة، بس بعنوان وسطر بيقولوا إنها شهرية ومش
    // متأثرة بالفترة. القايمة بتتبني باللي ظاهر، فبننزل لها الأول.
    for (var i = 0; i < 3; i++) {
      await tester.drag(find.byType(ListView).last, const Offset(0, -1600));
      await tester.pump();
      await pumpRealTime(tester, rounds: 3);
    }
    expect(find.byKey(const Key('analytics-month-compare-note')), findsOneWidget);
    expect(find.textContaining('مقارنة شهرية كاملة'), findsOneWidget);
  });

  testWidgets('الكارت بيجمع لبعضه لما المبالغ فيها كسور',
      (WidgetTester tester) async {
    // 1,240.50 + 64 = 1,304.50 مصروف. التقريب لوحده كان بيطلع المصروف 1,305
    // والصافي 1,896، واللي بيجمع الأربعة كان يوصل 1,895.
    final db = app.DatabaseService.instance;
    await tester
        .runAsync(() => app.DatabaseService.useInMemoryDatabaseForTesting());
    await tester.runAsync(() async {
      await db.clearAllForTesting();
      await db.addAccount(
          bankName: 'البنك التجاري الدولي - CIB',
          accountType: 'credit_card',
          last4: '6520',
          initialBalance: 50000);
    });
    await _importAt(
        tester, db, _debit(1240.50, 'CARREFOUR', '14-DEC-2026', '10:00'),
        DateTime(2026, 12, 14, 10));
    await _importAt(tester, db, _debit(64, 'UBER TRIP', '14-DEC-2026', '08:10'),
        DateTime(2026, 12, 14, 8, 10));
    await _importAt(
        tester,
        db,
        'Your account was credited with EGP 3,000.00 salary on 14-DEC-2026 09:00. '
            'Available credit limit is EGP 54,000.00.',
        DateTime(2026, 12, 14, 9));
    await _importAt(
        tester,
        db,
        'Your Credit Card ending with 6520 was refunded EGP 200.00 from CARREFOUR '
            'on 14-DEC-2026 12:00. Available credit limit is EGP 54,200.00.',
        DateTime(2026, 12, 14, 12));
    await _boot(tester);
    await _openAnalytics(tester);
    await _pick(tester, AnalyticsRange.today);

    // الهيدر فوق: 3,000 دخل، 1,305 مصروف، 200 استرداد، 1,895 صافي.
    expect(find.text(_money('+', '3,000')), findsOneWidget);
    expect(find.text(_money('-', '1,305')), findsWidgets);
    expect(find.text(_money('+', '200')), findsOneWidget);
    expect(find.text(_money('+', '1,895')), findsOneWidget);
    // صفوف التصنيفات (1,241 أكل + 64 مواصلات = 1,305) تحت كارت الالتزامات،
    // والقايمة بتتبني باللي ظاهر بس، فبننزل لها الأول.
    for (var i = 0; i < 4; i++) {
      await tester.drag(find.byType(ListView).last, const Offset(0, -1600));
      await tester.pump();
      await pumpRealTime(tester, rounds: 3);
    }
    // ignore: avoid_print
    print('AP breakdown: ${tester.widgetList<Text>(find.byType(Text)).map((Text t) => t.data).where((String? d) => d != null && d.contains('ج.م')).toList()}');
    expect(find.text('1,241 ج.م'), findsOneWidget);
    expect(find.text('64 ج.م'), findsOneWidget);
    // والجمع: 3,000 − 1,305 + 200 = 1,895، و1,241 + 64 = 1,305.
    expect(3000 - 1305 + 200, 1895);
    expect(1241 + 64, 1305);
  });
}
