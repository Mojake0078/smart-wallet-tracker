// خانة «آخر أرقام الحساب»: مثال واحد في مكان واحد، والديكور مابيتحفظش.
//
// اللي اتصلح: العنوان كان فيه مثالين («مثال: 6520 أو x007») والاتنين بيتقروا
// كقيمة. بقى العنوان من غير مثال، والـhint هو المثال الوحيد، وباهت.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/account_variants.dart';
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

  Future<void> settle(WidgetTester tester, [int frames = 8]) async {
    for (var i = 0; i < frames; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pump(const Duration(milliseconds: 150));
      drainPlatformExceptions(tester);
    }
  }

  Future<void> openSheet(WidgetTester tester) async {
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
    await tester.runAsync(() async {
      await app.DatabaseService.instance.clearAllForTesting();
    });
    await tester.pumpWidget(const app.SmartBankTrackerApp());
    await settle(tester, 6);
    await pumpRealTime(tester, rounds: 4);
    await settle(tester, 6);
    final Finder add = find.text('إضافة حساب أو بطاقة بنكية');
    await tester.ensureVisible(add.first);
    await settle(tester, 4);
    await tester.tap(add.first);
    await settle(tester, 10);
  }

  TextField tailField(WidgetTester tester) =>
      tester.widget<TextField>(find.byKey(const Key('account-tail-input')));

  testWidgets('المثال مرة واحدة: العنوان من غيره، والـhint باهت', (
    WidgetTester tester,
  ) async {
    await openSheet(tester);

    final TextField field = tailField(tester);
    final InputDecoration decoration = field.decoration!;

    expect(decoration.labelText, 'آخر أرقام الحساب');
    expect(decoration.labelText, isNot(contains('مثال')));
    expect(decoration.labelText, isNot(contains(kAccountTailExample)));
    expect(
      decoration.hintText,
      kAccountTailExample,
      reason: 'المثال الوحيد مكانه الـhint',
    );

    final Color hintColor = decoration.hintStyle!.color!;
    expect(
      hintColor.opacity,
      lessThan(1.0),
      reason: 'الـhint لازم يكون أبهت من النص المكتوب',
    );

    // والخانة فاضية: الـhint مابيدخلش الـcontroller.
    expect(field.controller!.text, isEmpty);
  });

  testWidgets('الحفظ من غير كتابة مايكتبش رقم — ولا المثال', (
    WidgetTester tester,
  ) async {
    await openSheet(tester);

    await tester.tap(find.text('حفظ وتفعيل الربط التلقائي'));
    await settle(tester, 6);

    expect(find.byKey(const Key('account-tail-input')), findsOneWidget);
    expect(find.text('اكتب آخر أرقام الحساب'), findsWidgets);

    final List<Map<String, dynamic>> accounts =
        await tester.runAsync(
          () => app.DatabaseService.instance.getAccounts(),
        ) ??
        <Map<String, dynamic>>[];
    expect(accounts, isEmpty);
    expect(tailField(tester).controller!.text, isEmpty);
  });

  testWidgets('اللي المستخدم كتبه هو الوحيد اللي بيتحفظ', (
    WidgetTester tester,
  ) async {
    await openSheet(tester);

    await tester.enterText(find.byKey(const Key('account-tail-input')), '4411');
    await tester.tap(find.byKey(const Key('account-tail-add')));
    await settle(tester, 4);
    expect(find.byKey(const Key('account-tail-chip-0')), findsOneWidget);

    await tester.tap(find.text('حفظ وتفعيل الربط التلقائي'));
    await settle(tester, 8);

    final List<Map<String, dynamic>> accounts =
        await tester.runAsync(
          () => app.DatabaseService.instance.getAccounts(),
        ) ??
        <Map<String, dynamic>>[];
    expect(accounts, hasLength(1));
    expect(accounts.single['last4'], '4411');
    final List<String> writings =
        await tester.runAsync(
          () => app.DatabaseService.instance.accountWritings(
            accounts.single['id'] as int,
          ),
        ) ??
        <String>[];
    expect(writings, <String>['4411']);
  });
}
