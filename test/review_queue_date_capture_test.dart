// لقطة قايمة المراجعة: صيغة اليوم جنب الوقت، بعد ما اتوحّدت في date_display.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/review_queue.dart';
import 'package:smart_bank_tracker_egypt/review_queue_page.dart';

import 'shot_helper.dart';

void main() {
  testWidgets('review queue day format', (WidgetTester tester) async {
    await loadAlexandria();
    tester.view.physicalSize = const Size(360 * 3, 900 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final GlobalKey key = GlobalKey();
    final List<ReviewMessage> messages = <ReviewMessage>[
      ReviewMessage(
        id: 1,
        messageKey: 'key-1',
        sender: 'CIB',
        body: 'تم خصم 250.00 جم من بطاقتك رقم 6520 عند CARREFOUR يوم 10/12/2026.',
        receivedAt: DateTime(2026, 12, 10, 18, 20),
        status: ReviewStatus.pending,
      ),
    ];

    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        locale: const Locale('ar'),
        theme: harnessTheme(Brightness.dark),
        home: ReviewQueuePage(
          load: () async => messages,
          dismiss: (int id, String reason) async {},
          createTransaction: (ReviewTransactionDraft draft) async => 0,
          createTransactionOnAccounts:
              (ReviewTransactionDraft draft) async => 0,
          loadAccounts: () async => <Map<String, dynamic>>[],
          matchAccounts: (String sender, String body) async =>
              <Map<String, dynamic>>[],
        ),
      ),
    ));
    await tester.pumpAndSettle();

    final RenderRepaintBoundary boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final File out = File('test/shots/review-queue-date.png');
    await tester.runAsync(() async {
      final ui.Image image = await boundary.toImage(pixelRatio: 2);
      final ByteData? data =
          await image.toByteData(format: ui.ImageByteFormat.png);
      out.parent.createSync(recursive: true);
      out.writeAsBytesSync(data!.buffer.asUint8List());
    });
    expect(out.lengthSync(), greaterThan(1000));
  });
}
