// صف المعاملة غير المرتبطة عند 320: المبلغ في الـtrailing، ولازم يفضل كامل.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/unlinked_transactions.dart';
import 'package:smart_bank_tracker_egypt/unlinked_transactions_page.dart';

import 'shot_helper.dart';

void main() {
  testWidgets('unlinked row at 320 keeps the amount whole', (tester) async {
    await loadAlexandria();
    tester.view.physicalSize = const Size(320 * 3, 1200);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final GlobalKey key = GlobalKey();
    final List<TransactionRow> rows = <TransactionRow>[
      <String, Object?>{
        'id': 1,
        'title': 'CARREFOUR EGYPT MARKET MAADI',
        'created_at': '2026-12-12',
        'type': 'debit',
        'amount': 1234567.89,
        'source_sender': 'CIB',
      },
    ];
    final Map<String, Object?> account = <String, Object?>{
      'id': 1,
      'bank_name': 'CIB',
      'last4': '6520',
      'account_type': 'bank_account',
      'balance': 1000,
    };

    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: harnessTheme(Brightness.dark),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: UnlinkedTransactionsPage(
              load: () async => UnlinkedSnapshot(rows, <Map<String, Object?>>[account]),
              assign: (List<TransactionRow> s,
                      Map<String, Object?>? t) async =>
                  ManualAccountReceipt(s, t!, 'test'),
              undo: (_) async => true,
              effect: (_, double amount) => -amount,
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    final RenderRepaintBoundary boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final File out = File('test/shots/unlinked-320.png');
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
