import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart';
import 'package:smart_bank_tracker_egypt/money_format.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'shot_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  testWidgets('home chips count linked credits and debits only', (
    tester,
  ) async {
    final phase = Platform.environment['HOME_HEADER_CAPTURE'];
    final before = phase == 'before';
    await loadAlexandria();
    final flutterRoot = Platform.environment['FLUTTER_ROOT'];
    if (phase != null && flutterRoot != null) {
      final font = File(
        '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
      );
      final loader = FontLoader('MaterialIcons')
        ..addFont(Future.value(ByteData.sublistView(font.readAsBytesSync())));
      await loader.load();
      final fallback = File('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf');
      if (fallback.existsSync()) {
        final fallbackLoader = FontLoader('Roboto')
          ..addFont(
            Future.value(ByteData.sublistView(fallback.readAsBytesSync())),
          );
        await fallbackLoader.load();
      }
    }
    for (final channel in [
      'smart_wallet/sms_inbox_events',
      'smart_wallet/sms_inbox',
      'flutter.baseflow.com/permissions/methods',
      'dev.fluttercommunity.plus/connectivity',
      'dev.fluttercommunity.plus/connectivity_status',
      'dev.fluttercommunity.plus/connectivity_plus',
      'flutter_sms_inbox',
    ]) {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        MethodChannel(channel),
        (_) async => null,
      );
    }
    tester.view.physicalSize = const Size(640, 1440);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final db = DatabaseService.instance;
    await tester.runAsync(() async {
      await DatabaseService.useInMemoryDatabaseForTesting();
      await db.createAccount(
        bankName: 'NBE',
        last4: '4512',
        accountType: 'bank_account',
        initialBalance: 12500,
      );
      final cases = [
        ('NBE', 'تم خصم مبلغ 275 جم من حسابك ***4512 لدى SHOP.'),
        ('NBE', 'تم إضافة مبلغ 650 جم إلى حسابك ***4512.'),
        ('Other', 'تم خصم مبلغ 9000 جم من حسابك ***4512 لدى STORE.'),
        ('Other', 'تم إضافة مبلغ 6000 جم إلى حسابك ***4512.'),
      ];
      for (final (sender, sms) in cases) {
        expect(await db.processIncomingSms(sender, sms), isTrue);
      }
      expect(
        (await db.getTransactions()).where((r) => r['account_id'] == null),
        hasLength(2),
      );
    });

    final root = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(key: root, child: const SmartBankTrackerApp()),
    );
    final label = find.text('إجمالي الرصيد المتاح');
    for (var walk = 0; walk < 20 && label.evaluate().isEmpty; walk++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump(const Duration(milliseconds: 100));
      drainPlatformExceptions(tester);
    }
    expect(label, findsOneWidget);
    Finder money(String text) => find.byWidgetPredicate(
      (widget) => widget is MoneyText && widget.data == text,
    );
    void assertHeader() {
      expect(
        money('إضافة: +${formatMoney(before ? 6650 : 650, decimals: false)}'),
        findsOneWidget,
      );
      expect(
        money('خصم: -${formatMoney(before ? 9275 : 275, decimals: false)}'),
        findsOneWidget,
      );
      expect(money(formatMoney(12875)), findsWidgets);
      expect(
        find.text('من الحسابات المربوطة فقط'),
        before ? findsNothing : findsOneWidget,
      );
    }

    Future<void> capture(String theme) async {
      if (phase == null) return;
      final boundary =
          root.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 2);
        final png = (await image.toByteData(format: ui.ImageByteFormat.png))!;
        await File('/downloads/home-header-$phase-$theme.png')
            .writeAsBytes(png.buffer.asUint8List());
        image.dispose();
      });
    }

    assertHeader();
    await capture('dark');
    await tester.tap(find.byTooltip('تبديل الوضع الليلي والنهاري').first);
    await tester.pumpAndSettle();
    assertHeader();
    await capture('light');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.runAsync(db.closeForTesting);
  });
}
