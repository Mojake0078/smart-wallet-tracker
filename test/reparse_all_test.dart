// «إعادة قراءة كل الرسائل»: بتعيد تحليل النص الخام المحفوظ بالبارسر الحالي،
// بتصلّح الصف، مابتكررش ومابتيمسحش ومابتحركش رصيد، وآمنة لو اتشغلت مرتين.
import 'package:smart_bank_tracker_egypt/money_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:smart_bank_tracker_egypt/settings_page.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_isolation.dart';
import 'shot_helper.dart';

const String _wallet =
    'تم تحويل مبلغ 500 جنيه لرقم 01012345678 بنجاح. مصاريف الخدمة 1 جنيه. '
    'رصيدك الحالي في فودافون كاش هو 1,499 جنيه.';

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

Future<int> _insertLegacyRow(
  app.DatabaseService db, {
  required String raw,
  required String title,
  required String type,
  required String category,
  String? accountTail,
  int? accountId,
}) async {
  final Database raw0 = await db.database;
  return raw0.insertPounds('transactions', <String, Object?>{
    'account_id': accountId,
    'title': title,
    'type': type,
    'amount': 500.0,
    'category': category,
    'raw_sms': raw,
    'source_sender': 'vodafonecash',
    'received_at': '2026-12-12T20:00:00.000',
    'dedupe_key': 'legacy-${title.hashCode}-$type',
    'created_at': '2026-12-12T20:00:00.000',
    'account_tail': accountTail,
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  test('بتصلّح الصف من غير تكرار ولا حركة رصيد', () async {
    final app.DatabaseService db = app.DatabaseService.instance;
    await db.clearAllForTesting();
    await db.addAccount(
      bankName: 'فودافون كاش',
      accountType: 'wallet',
      last4: '9923',
      initialBalance: 1000,
    );
    final int accountId = (await db.getAccounts()).single['id'] as int;
    final int id = await _insertLegacyRow(
      db,
      raw: _wallet,
      // العنوان القديم اللي كان بيكتب «تحويل إلى الرقم» تحت «التاجر».
      title: 'تحويل إلى 01012345678',
      type: 'credit',
      category: 'دخل واسترداد',
      accountTail: '0000',
      accountId: accountId,
    );

    final app.ReparsePlan plan = await db.planReparseAll();
    expect(plan.total, 1);
    expect(plan.changed, 1);

    expect(await db.reparseAllMessages(), 1);

    final List<Map<String, dynamic>> rows = await db.getTransactions();
    expect(rows.length, 1, reason: 'مفيش صف اتزاد');
    final Map<String, dynamic> row = rows.single;
    expect(row['id'], id);
    expect(row['type'], 'debit');
    expect(row['title'], 'تحويل إلى محفظة 01012345678');
    expect(row['counterparty'], '01012345678');
    expect(row['account_tail'], isNull);
    expect(row['category'], 'تحويلات');

    // الرصيد زي ما هو: إعادة القراءة مابتلمسش الحساب.
    expect((await db.getAccounts()).single['balance'], 1000);

    // التشغيل التاني بيلاقي صفر تغيير.
    expect((await db.planReparseAll()).changed, 0);
    expect(await db.reparseAllMessages(), 0);
    expect((await db.getTransactions()).length, 1);
  });

  test('رسالة مابقاش البارسر يقراها بتفضل زي ما هي', () async {
    final app.DatabaseService db = app.DatabaseService.instance;
    await db.clearAllForTesting();
    await _insertLegacyRow(
      db,
      raw: 'كلام مالوش أي مبلغ',
      title: 'صف قديم',
      type: 'debit',
      category: 'مصاريف عامة',
    );
    expect((await db.planReparseAll()).changed, 0);
    expect(await db.reparseAllMessages(), 0);
    expect((await db.getTransactions()).single['title'], 'صف قديم');
  });

  testWidgets('الصف في الإعدادات بيعرض العدد قبل ما ينفّذ', (
    WidgetTester tester,
  ) async {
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
    final app.DatabaseService db = app.DatabaseService.instance;
    await tester.runAsync(() async {
      await db.clearAllForTesting();
      await _insertLegacyRow(
        db,
        raw: _wallet,
        title: 'تحويل إلى 01012345678',
        type: 'credit',
        category: 'دخل واسترداد',
      );
    });

    await tester.pumpWidget(const app.SmartBankTrackerApp());
    Future<void> settle([int frames = 8]) async {
      for (var i = 0; i < frames; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 300)),
        );
        await tester.pump(const Duration(milliseconds: 150));
        drainPlatformExceptions(tester);
      }
    }

    await settle();
    await tester.tap(find.text('الإعدادات').last);
    await settle();

    final Finder list = find.descendant(
      of: find.byType(SettingsPage),
      matching: find.byType(ListView),
    );
    for (
      var i = 0;
      i < 10 &&
          find.byKey(const Key('settings-reparse-all')).evaluate().isEmpty;
      i++
    ) {
      await tester.drag(list.first, const Offset(0, -240));
      await tester.pump(const Duration(milliseconds: 200));
    }
    await tester.ensureVisible(find.byKey(const Key('settings-reparse-all')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('settings-reparse-all')));
    await tester.pump(const Duration(milliseconds: 200));
    await settle(6);

    expect(find.byKey(const Key('reparse-preview-dialog')), findsOneWidget);
    expect(find.textContaining('1 صف هيتصلح'), findsOneWidget);

    await tester.tap(find.byKey(const Key('reparse-confirm')));
    await settle(6);
    expect(
      (await tester.runAsync(() => db.getTransactions()))!.single['title'],
      'تحويل إلى محفظة 01012345678',
    );
    // السنيك بار بيسيب مؤقت شغّال، والاختبار لازم يخليه يخلص.
    await tester.pump(const Duration(seconds: 5));
    await settle(2);
  });
}
