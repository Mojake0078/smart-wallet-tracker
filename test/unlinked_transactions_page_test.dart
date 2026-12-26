import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/settings_page.dart';
import 'package:smart_bank_tracker_egypt/unlinked_transactions.dart';
import 'package:smart_bank_tracker_egypt/unlinked_transactions_page.dart';

import 'shot_helper.dart';

void main() {
  testWidgets(
    'Settings count opens list; batch requires an explicit account and confirmation',
    (tester) async {
      await loadAlexandria();
      final flutterRoot = Platform.environment['FLUTTER_ROOT'];
      if (Platform.environment['UNLINKED_CAPTURE'] == '1' &&
          flutterRoot != null) {
        final font = File(
          '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
        );
        final loader = FontLoader('MaterialIcons')
          ..addFont(Future.value(ByteData.sublistView(font.readAsBytesSync())));
        await loader.load();
      }
      tester.view.physicalSize = const Size(720, 1440);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final root = GlobalKey();
      final rows = <TransactionRow>[
        {
          'id': 1,
          'title': 'Carrefour',
          'created_at': '2026-12-12',
          'type': 'debit',
          'amount': 100,
          'source_sender': 'CIB',
        },
        {
          'id': 2,
          'title': 'عملية شراء',
          'created_at': '2026-12-11',
          'type': 'debit',
          'amount': 200,
        },
      ];
      final account = <String, Object?>{
        'id': 1,
        'bank_name': 'البنك التجاري الدولي - CIB',
        'last4': '6520',
        'account_type': 'bank_account',
        'balance': 1000,
      };
      var writes = 0;
      var assigned = false;
      await tester.pumpWidget(
        RepaintBoundary(
          key: root,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: harnessTheme(Brightness.dark),
            home: Builder(
              builder: (context) => Directionality(
                textDirection: TextDirection.rtl,
                child: Scaffold(
                  body: SettingsPage(
                    isDarkMode: true,
                    onToggleTheme: () {},
                    onBackupRestore: () {},
                    onImportOldSms: () {},
                    onSyncAccounts: () {},
                    onContact: () {},
                    onCrashLog: () {},
                    unlinkedCount: 2,
                    onUnlinkedTransactions: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => UnlinkedTransactionsPage(
                          load: () async =>
                              UnlinkedSnapshot(assigned ? [] : rows, [account]),
                          assign: (selected, target) async {
                            writes++;
                            expect(selected, rows);
                            expect(target, account);
                            assigned = true;
                            return ManualAccountReceipt(rows, account, 'test');
                          },
                          undo: (_) async {
                            assigned = false;
                            return true;
                          },
                          effect: (_, amount) => -amount,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      final entry = find.byKey(const Key('settings-unlinked-transactions'));
      await tester.ensureVisible(entry);
      // الصف تحت قسم «المظهر واللغة» اللي كبر بسويتش الثيم الكحلي، فالسكرول
      // محتاج فريم يقف قبل الدوس وإلا الدوس بيقع على مكان الصف القديم.
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: entry, matching: find.text('2 معاملتان')),
        findsOneWidget,
      );
      await tester.tap(entry);
      await tester.pumpAndSettle();
      expect(find.textContaining('12/12/2026'), findsOneWidget);
      expect(find.textContaining('CIB'), findsOneWidget);
      expect(find.textContaining('غير معروف'), findsOneWidget);
      expect(find.textContaining('\u2212100.00'), findsOneWidget);
      await tester.tap(find.byKey(const Key('unlinked-row-1')));
      await tester.pumpAndSettle();
      expect(find.text('سيبها من غير حساب'), findsOneWidget);
      await tester.tap(find.text('إلغاء'));
      await tester.pumpAndSettle();
      for (final id in [1, 2]) {
        await tester.tap(find.byKey(Key('unlinked-select-$id')));
      }
      await tester.pumpAndSettle();
      if (Platform.environment['UNLINKED_CAPTURE'] == '1') {
        final boundary =
            root.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        await tester.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: 2);
          final bytes = (await image.toByteData(
            format: ui.ImageByteFormat.png,
          ))!;
          await File('/downloads/unlinked-transactions-preview.png')
              .writeAsBytes(bytes.buffer.asUint8List());
          image.dispose();
        });
      }
      await tester.tap(find.text('اختار حساب للمحدد (2)'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('manual-account-1')));
      await tester.pumpAndSettle();
      expect(find.textContaining('700.00'), findsOneWidget);
      expect(writes, 0);
      await tester.tap(find.text('اربط وعدّل الرصيد'));
      await tester.pumpAndSettle();
      expect(writes, 1);
      expect(find.text('مفيش معاملات من غير حساب.'), findsOneWidget);
      await tester.tap(find.text('تراجع'));
      await tester.pumpAndSettle();
      expect(find.text('Carrefour'), findsOneWidget);

      // تحميل الخطوط بيسيب frame callback معلّق بعد ما الشجرة بتتفك (رسالة
      // «خطوط النظام اتغيّرت» بتوصل متأخرة)، فبنفك الشجرة ونستنّى الرسالة.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pump();
    },
  );
}
