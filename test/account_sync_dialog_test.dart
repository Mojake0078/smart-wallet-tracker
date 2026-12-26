import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/account_sync.dart';
import 'package:smart_bank_tracker_egypt/account_sync_dialog.dart';
import 'package:smart_bank_tracker_egypt/settings_page.dart';

import 'shot_helper.dart';

void main() {
  const affected = AccountSyncAccount(
    id: 1,
    name: 'البنك التجاري الدولي',
    last4: '6520',
    isCreditCard: false,
    balance: 900,
    delta: -150,
    transactionNet: -250,
    links: 1,
  );
  final preview = AccountSyncPreview(links: {7: 1}, accounts: [affected]);
  final root = GlobalKey();

  testWidgets(
    'Settings performs no action until one of the preview buttons is pressed',
    (tester) async {
      await loadAlexandria();
      tester.view.physicalSize = const Size(720, 1440);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final confirmed = <AccountSyncMode?>[];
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
                    onContact: () {},
                    onCrashLog: () {},
                    onSyncAccounts: () async => confirmed.add(
                      await showDialog<AccountSyncMode>(
                        context: context,
                        builder: (_) => AccountSyncDialog(preview: preview),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      final sync = find.byKey(const Key('settings-sync-accounts'));
      await tester.ensureVisible(sync);
      // الصفحة بقت أطول (صفوف جديدة)، فالسكرول محتاج فريم يقف قبل الدوس وإلا
      // الدوس بيقع على مكان الصف القديم والحوار مابيفتحش.
      await tester.pumpAndSettle();
      await tester.tap(sync);
      await tester.pumpAndSettle();
      expect(
        find.byType(AccountSyncDialog),
        findsOneWidget,
        reason: 'الحوار مافتحش، فالباقي كله هيقع على finder غلط',
      );
      expect(confirmed, isEmpty);
      expect(find.text('اربط بس'), findsOneWidget);
      expect(
        find.widgetWithText(FilledButton, 'اربط وعدّل الرصيد'),
        findsOneWidget,
      );
      expect(find.text('900.00'), findsOneWidget);
      expect(find.textContaining('\u2212150.00'), findsOneWidget);
      expect(find.textContaining('\u2212250.00'), findsOneWidget);
      expect(find.textContaining('750.00'), findsOneWidget);
      expect(find.textContaining('ممكن تتحسب مرتين'), findsOneWidget);
      if (Platform.environment['ACCOUNT_SYNC_CAPTURE'] == '1') {
        final boundary =
            root.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        await tester.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: 2);
          final png = (await image.toByteData(format: ui.ImageByteFormat.png))!;
          await File('/downloads/account-sync-preview.png')
              .writeAsBytes(png.buffer.asUint8List());
          image.dispose();
        });
      }
      await tester.tap(find.text('إلغاء'));
      await tester.pumpAndSettle();
      expect(confirmed, [null]);
      await tester.tap(sync);
      await tester.pumpAndSettle();
      await tester.tap(find.text('اربط بس'));
      await tester.pumpAndSettle();
      expect(confirmed, [null, AccountSyncMode.linkOnly]);
      await tester.tap(sync);
      await tester.pumpAndSettle();
      await tester.tap(find.text('اربط وعدّل الرصيد'));
      await tester.pumpAndSettle();
      expect(confirmed, [
        null,
        AccountSyncMode.linkOnly,
        AccountSyncMode.linkAndAdjust,
      ]);
      expect(tester.takeException(), isNull);
      // تحميل الخطوط بيوصل كرسالة نظام بعد ما الشجرة بتتبني، وبيسيب frame
      // callback معلّق بعد الاختبار فبيوقع «An animation is still running».
      // بنفك الشجرة، ونسيب رسالة النظام توصل في الوقت الحقيقي، ونصوّر فريم.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pump();
    },
  );
}
