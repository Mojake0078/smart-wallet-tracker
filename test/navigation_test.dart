// التبويبات التلاتة: الرئيسية فيها المحفظة، التحليلات فيها الأرقام، والإعدادات
// فيها «اتصل بينا» وسجل الأعطال. والاختبار بيمسك البابين بتوع «اتصل بينا»
// لأن المشكلة الأصلية كانت إن الباب موجود ومش ظاهر.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:smart_bank_tracker_egypt/settings_page.dart';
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

void _drain(WidgetTester tester) => drainPlatformExceptions(tester);

/// بيدوس على تبويب وبيدي الصفحة الجديدة وقت تحمّل بياناتها، بدل ما يفترض إن
/// لفّة واحدة كفاية بعد ما زاد شغل القراءة في الفتح.
Future<void> _openTab(WidgetTester tester, String label) async {
  await tester.tap(find.text(label).last);
  for (var i = 0; i < 3; i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 250)));
    await tester.pump(const Duration(milliseconds: 150));
    _drain(tester);
  }
}

Future<void> _boot(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const app.SmartBankTrackerApp());
  // تِسع لفّات مش ست: الفتح بقى بيقرا صفحة المعاملات وعددها والإجماليات
  // وعدد اللي من غير حساب قبل ما الرئيسية تترسم، فالوقت اللي كان كفاية
  // بقى ناقص.
  for (var i = 0; i < 9; i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
    await tester.pump(const Duration(milliseconds: 150));
    _drain(tester);
  }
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
              MethodChannel(name), (MethodCall call) async => null);
    }
  });

  testWidgets('three destinations, wallet lives inside home',
      (WidgetTester tester) async {
    await _boot(tester);

    final BottomNavigationBar bar = tester.widget<BottomNavigationBar>(
        find.byType(BottomNavigationBar));
    expect(bar.items.length, 3);
    expect(bar.items.map((BottomNavigationBarItem i) => i.label).toList(),
        <String>['الرئيسية', 'التحليلات', 'الإعدادات']);
    // المحفظة مابقتش تبويب.
    expect(find.text('المحفظة'), findsNothing);

    // الرئيسية فيها زر الإضافة بتاع المحفظة.
    expect(find.text('إضافة حساب أو بطاقة بنكية'), findsOneWidget);
  });

  testWidgets('analytics carries the numbers, settings carries the help',
      (WidgetTester tester) async {
    await _boot(tester);

    await _openTab(tester, 'التحليلات');
    await tester.scrollUntilVisible(find.text('تحليل المصاريف'), 300,
        scrollable: find
            .descendant(
                of: find.byKey(const Key('analytics-list')),
                matching: find.byType(Scrollable))
            .first);
    await tester.pump();
    expect(find.text('تحليل المصاريف'), findsOneWidget);
    // الرسم مابقاش في الرئيسية.
    await _openTab(tester, 'الرئيسية');
    expect(find.text('تحليل المصاريف'), findsNothing);

    await _openTab(tester, 'الإعدادات');
    expect(find.byType(SettingsPage), findsOneWidget);
    // الإعدادات قايمة بتتبني بالسكرول، فالصف اللي تحت الشاشة مش موجود في
    // الشجرة أصلاً: كل صف جديد في «بياناتك» بينزّل «الإصدار» و«سجل التغييرات»
    // تحت الشاشة، والاختبار كان بيدوّر عليهم من غير ما ينزل. اللي فوق بيتأكد
    // قبل النزول، واللي تحت بعده.
    for (final String key in <String>[
      'settings-dark-mode',
      'settings-language',
      'settings-backup',
    ]) {
      expect(find.byKey(Key(key)), findsOneWidget, reason: 'مفقود: $key');
    }
    final Finder settingsList = find.descendant(
        of: find.byType(SettingsPage), matching: find.byType(ListView));
    for (final String key in <String>[
      'settings-review-queue',
      'settings-app-lock',
      'settings-lock-timeout',
      'settings-contact',
      'settings-crash-log',
      'settings-version',
      'settings-changelog',
    ]) {
      for (var i = 0; i < 20 && find.byKey(Key(key)).evaluate().isEmpty; i++) {
        await tester.drag(settingsList.first, const Offset(0, -240));
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(find.byKey(Key(key)), findsOneWidget, reason: 'مفقود: $key');
    }
  });

  testWidgets('contact opens from settings', (WidgetTester tester) async {
    await _boot(tester);
    await _openTab(tester, 'الإعدادات');

    // الصف بينزل تحت الشاشة مع كل صف جديد في «بياناتك» أو قسم جديد، فالاختبار
    // بينزل له بدل ما يفترض إنه ظاهر.
    final Finder list = find.descendant(
        of: find.byType(SettingsPage), matching: find.byType(ListView));
    for (var i = 0;
        i < 20 && find.byKey(const Key('settings-contact')).evaluate().isEmpty;
        i++) {
      await tester.drag(list.first, const Offset(0, -240));
      await tester.pump(const Duration(milliseconds: 200));
    }
    // الصف ممكن يبقى على حرف الشاشة تحت شريط التبويبات، فبنجيبه في النص
    // الأول وبعدها بندوس عليه.
    await tester.ensureVisible(find.byKey(const Key('settings-contact')));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.byKey(const Key('settings-contact')));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 120));
      _drain(tester);
    }
    expect(find.text('عايز تكلمنا؟'), findsOneWidget);
    expect(
        find.textContaining('github.com/Mojake0078/smart-wallet-tracker'),
        findsOneWidget);
  });

  testWidgets('the overflow menu is gone, and its rows live on the page',
      (WidgetTester tester) async {
    await _boot(tester);

    // القائمة ⋮ اتشالت خلاص: مفيش زرار قائمة في الشريط العلوي.
    expect(find.byTooltip('القائمة'), findsNothing);
    expect(find.byType(PopupMenuButton<String>), findsNothing);

    await _openTab(tester, 'الإعدادات');
    final Finder list = find.descendant(
        of: find.byType(SettingsPage), matching: find.byType(ListView));

    // «النسخ الاحتياطي والاسترداد» و«اتصل بينا» صفوف عادية في الصفحة.
    for (final String key in <String>[
      'settings-backup',
      'settings-contact',
      'settings-crash-log',
    ]) {
      for (var i = 0;
          i < 28 && find.byKey(Key(key)).evaluate().isEmpty;
          i++) {
        await tester.drag(list.first, const Offset(0, -240));
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(find.byKey(Key(key)), findsOneWidget, reason: 'مفقود: $key');
    }
  });

  testWidgets('the last row clears the bottom bar', (WidgetTester tester) async {
    await _boot(tester);
    await _openTab(tester, 'الإعدادات');

    final Finder list = find.descendant(
        of: find.byType(SettingsPage), matching: find.byType(ListView));
    for (var i = 0;
        i < 48 && find.byKey(const Key('settings-changelog')).evaluate().isEmpty;
        i++) {
      await tester.drag(list.first, const Offset(0, -260));
      await tester.pump(const Duration(milliseconds: 200));
    }
    // آخر الصفحة: بننزل لحد ما مفيش نزول.
    for (var i = 0; i < 10; i++) {
      await tester.drag(list.first, const Offset(0, -400));
      await tester.pump(const Duration(milliseconds: 200));
    }

    // سجل التغييرات لسه موجود، بس مش آخر صف: صفوف مسارات ORA بتتحط بعده من
    // نقطة التسجيل، فاللي بيتقاس على شريط التبويبات هو آخر صف في الصفحة فعلاً.
    //
    // آخر صف بيتاخد من الشجرة نفسها (آخر ListTile جوه القايمة) مش بالاسم:
    // لما اتضاف مسار جديد تحت، الاسم القديم بقى صف في النص وطلع فوق الشاشة،
    // والاختبار كان بيقول إنه «تحت الشريط» وهو مش تحت الشريط أصلاً.
    final Finder changelog = find.byKey(const Key('settings-changelog'));
    expect(changelog, findsOneWidget);
    final Finder lastRow =
        find.descendant(of: list, matching: find.byType(ListTile)).last;
    expect(lastRow, findsOneWidget, reason: 'لازم يكون فيه صف أخير');
    // الحالة اللي بنقيسها: إحنا في آخر الصفحة فعلًا. من غير الشرط ده، «آخر صف
    // ظاهر» ممكن يعدّي وإحنا في نص الصفحة.
    final ScrollableState scrollable = tester.state<ScrollableState>(
        find.descendant(of: list, matching: find.byType(Scrollable)).first);
    expect(scrollable.position.pixels,
        moreOrLessEquals(scrollable.position.maxScrollExtent, epsilon: 0.5),
        reason: 'الاختبار لازم يكون في آخر الصفحة قبل ما يقيس');
    final Rect rect = tester.getRect(lastRow);
    final Size screen = tester.view.physicalSize / tester.view.devicePixelRatio;
    // الشريط بيقعد في آخر ~٨٠ بكسل من الشاشة.
    expect(rect.bottom, lessThanOrEqualTo(screen.height - 56),
        reason: 'آخر صف لسه تحت شريط التبويبات');
    expect(rect.top, greaterThanOrEqualTo(0));
  });

  testWidgets('test tools are rows on the page, not a hidden menu',
      (WidgetTester tester) async {
    await _boot(tester);
    await _openTab(tester, 'الإعدادات');
    final Finder list = find.descendant(
        of: find.byType(SettingsPage), matching: find.byType(ListView));
    for (final String key in <String>[
      'settings-test-list',
      'settings-simulator',
      'settings-benchmark',
    ]) {
      for (var i = 0; i < 36 && find.byKey(Key(key)).evaluate().isEmpty; i++) {
        await tester.drag(list.first, const Offset(0, -260));
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(find.byKey(Key(key)), findsOneWidget, reason: 'مفقود: $key');
    }
  });
}
