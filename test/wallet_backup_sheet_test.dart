import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:smart_bank_tracker_egypt/settings_page.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_isolation.dart';
import 'shot_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  setUpAll(isolateTestDatabases);
  setUpAll(() async {
    await loadAlexandria();
    for (final name in [
      'x-slayer/notifications_channel',
      'x-slayer/notifications_event',
      'flutter.baseflow.com/permissions/methods',
      'dev.fluttercommunity.plus/connectivity',
      'dev.fluttercommunity.plus/connectivity_status',
      'dev.fluttercommunity.plus/connectivity_plus',
      'flutter_sms_inbox',
      'smart_wallet/sms_inbox_events',
    ]) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(MethodChannel(name), (_) async => null);
    }
  });

  testWidgets(
    'backup sheet distinguishes ZIP from legacy JSON on a narrow phone',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2100);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final boundary = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(key: boundary, child: const app.SmartBankTrackerApp()),
      );
      await pumpRealTime(tester, rounds: 10);
      await tester.tap(find.text('الإعدادات').last);
      await pumpRealTime(tester, rounds: 3);
      final list = find.descendant(
        of: find.byType(SettingsPage),
        matching: find.byType(Scrollable),
      );
      final tile = find.byKey(const Key('settings-backup'));
      await tester.scrollUntilVisible(tile, 220, scrollable: list.first);
      await tester.ensureVisible(tile);
      await tester.pumpAndSettle();
      // الصف آخر القايمة، وأي صف جديد فوقه بينزّله: في رن 2.1.0 نزل لحد
      // y=711 وشاشة الاختبار ٧٠٠، فالدوسة طلعت بره الشجرة والورقة ما فتحتش.
      // بنسحب لحد ما الصف يبقى قابل للدوس فعلًا، مش لحد ما يبقى موجود بس.
      for (var i = 0;
          i < 6 && tile.hitTestable().evaluate().isEmpty;
          i++) {
        await tester.drag(list.first, const Offset(0, -120));
        await tester.pumpAndSettle();
      }
      await tester.tap(tile.hitTestable());
      await tester.pumpAndSettle();
      expect(find.text('حفظ نسخة كاملة (ZIP)').hitTestable(), findsOneWidget);
      expect(
        find.text('استعادة من ملف (ZIP أو JSON)').hitTestable(),
        findsOneWidget,
      );
      expect(
        find.text('معاك نسخة JSON قديمة؟ تقدر تلصقها هنا:'),
        findsOneWidget,
      );
      drainPlatformExceptions(tester);
      final capture = Platform.environment['WALLET_BACKUP_CAPTURE'];
      if (capture != null) {
        await tester.runAsync(() async {
          final box =
              boundary.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary;
          final image = await box.toImage(pixelRatio: 2);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          await File(capture).writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }
      // A keyboard on a small phone leaves enough room to scroll instead of
      // pushing the older-JSON control past the bottom with a layout overflow.
      await tester.tap(find.byType(TextField).last);
      tester.view.viewInsets = const FakeViewPadding(bottom: 900);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await pumpRealTime(tester, rounds: 2);
    },
  );
}
