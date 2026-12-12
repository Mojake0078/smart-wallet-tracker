import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'shot_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  testWidgets('all four account tail characters fit at 320dp', (tester) async {
    final phase = Platform.environment['TAIL_CAPTURE'];
    await loadAlexandria();
    final flutterRoot = Platform.environment['FLUTTER_ROOT'];
    if (phase != null && flutterRoot != null) {
      final font = File(
          '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
      final loader = FontLoader('MaterialIcons')
        ..addFont(Future.value(ByteData.sublistView(font.readAsBytesSync())));
      await loader.load();
      final fallback = File('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf');
      if (fallback.existsSync()) {
        final fallbackLoader = FontLoader('Roboto')
          ..addFont(
              Future.value(ByteData.sublistView(fallback.readAsBytesSync())));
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
      'flutter_sms_inbox'
    ]) {
      tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(MethodChannel(channel), (_) async => null);
    }
    tester.view.physicalSize = const Size(640, 1440);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final db = DatabaseService.instance;
    await tester.runAsync(() async {
      await DatabaseService.useInMemoryDatabaseForTesting();
      await db.createAccount(
          bankName: 'بنك مصر - Banque Misr',
          last4: '7740',
          accountType: 'bank_account',
          initialBalance: 3000);
      expect((await db.getAccounts()).single['last4'], '7740');
    });

    final root = GlobalKey();
    await tester.pumpWidget(
        RepaintBoundary(key: root, child: const SmartBankTrackerApp()));
    final label = find.text('إجمالي الرصيد المتاح');
    for (var walk = 0; walk < 20 && label.evaluate().isEmpty; walk++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump(const Duration(milliseconds: 100));
      drainPlatformExceptions(tester);
    }
    expect(label, findsOneWidget);
    final suffix = find.text('•••• 7740');
    await tester.ensureVisible(suffix);
    await tester.pumpAndSettle();
    final paragraph = tester.renderObject<RenderParagraph>(suffix);
    final painter = TextPainter(
        text: paragraph.text,
        maxLines: 1,
        ellipsis: '…',
        textDirection: TextDirection.ltr)
      ..layout(maxWidth: paragraph.size.width);
    print(
        'STORED=7740 width=${paragraph.size.width} exceeded=${painter.didExceedMaxLines}');
    expect(painter.didExceedMaxLines, isFalse);
    expect(tester.widget<Text>(suffix).overflow, isNot(TextOverflow.ellipsis));
    painter.dispose();
    Future<void> capture() async {
      if (phase == null) return;
      final boundary =
          root.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 2);
        final png = (await image.toByteData(format: ui.ImageByteFormat.png))!;
        await File('/downloads/account-tail-320.png')
            .writeAsBytes(png.buffer.asUint8List());
        image.dispose();
      });
    }

    await capture();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.runAsync(db.closeForTesting);
  });
}
