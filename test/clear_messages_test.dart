// «مسح كل الرسائل»: بيمسح الرسايل المحفوظة وبيصفّر أرصدة الحسابات المفتوحة
// معاها، وبيسب الحسابات نفسها (والمقفولة) زي ما هي،
// والعداد اللي في التأكيد هو اللي بيتحذف فعلًا. آمن لو اتنادى مرتين.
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

const String _sms =
    'Purchase of EGP 120.00 on card ***4512 at UBER EGYPT on 10/12/2026 22:10.';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  test('بيمسح الرسايل ويصفّر الأرصدة المفتوحة', () async {
    final app.DatabaseService db = app.DatabaseService.instance;
    await db.clearAllForTesting();
    await db.addAccount(
      bankName: 'البنك الأهلي المصري - NBE',
      accountType: 'debit_card',
      last4: '4512',
      initialBalance: 1000,
    );
    await db.importSms('NBE', _sms, receivedAt: DateTime(2026, 12, 10, 22, 0));
    // صف في قايمة الرسايل اللي المحلّل رفضها (الاستيراد المباشر مابيسجلهاش،
    // الصندوق الحقيقي هو اللي بيسجل).
    final Database raw = await db.database;
    await raw.insert('sms_review_queue', <String, Object?>{
      'message_key': 'k1',
      'sender': 'cib',
      'body': 'كلام مالوش مبلغ',
      'received_at': '2026-12-10T22:05:00.000',
      'created_at': '2026-12-10T22:05:00.000',
    });

    final List<Map<String, dynamic>> accountsBefore = await db.getAccounts();
    final int count = await db.storedMessageCount();
    expect(count, greaterThanOrEqualTo(2));

    expect(await db.clearAllMessages(), count);
    expect((await db.getTransactions()).length, 0);
    expect(await db.storedMessageCount(), 0);

    // الحساب موجود، ورصيده رجع صفر.
    final List<Map<String, dynamic>> accountsAfter = await db.getAccounts();
    expect(accountsAfter.length, accountsBefore.length);
    expect((accountsAfter.single['balance'] as num).toDouble(), 0);

    // التشغيل التاني بيلاقي صفر.
    expect(await db.clearAllMessages(), 0);
  });

  test(
    'بيصفّر الرصيد حتى من غير رسايل، ومابيلمسش الكارت ولا المقفول',
    () async {
      final app.DatabaseService db = app.DatabaseService.instance;
      await db.clearAllForTesting();
      await db.addAccount(
        bankName: 'البنك الأهلي المصري - NBE',
        accountType: 'debit_card',
        last4: '4512',
        initialBalance: 1000,
      );
      final int open = (await db.getAccounts()).single['id'] as int;
      await db.addAccount(
        bankName: 'البنك التجاري الدولي - CIB',
        accountType: 'debit_card',
        last4: '6520',
        initialBalance: 500,
      );
      final int closing =
          (await db.getAccounts()).singleWhere(
                (Map<String, dynamic> a) => a['last4'] == '6520',
              )['id']
              as int;
      await (await db.database).update(
        'accounts',
        <String, Object?>{'closed_at': DateTime(2026, 12, 1).toIso8601String()},
        where: 'id = ?',
        whereArgs: <Object?>[closing],
      );
      await db.addAccount(
        bankName: 'البنك التجاري الدولي - CIB',
        accountType: 'credit_card',
        last4: '9999',
        initialBalance: 40000,
      );
      final int card =
          (await db.getAccounts()).singleWhere(
                (Map<String, dynamic> a) => a['last4'] == '9999',
              )['id']
              as int;

      // الصف بيعرض نفسه لو فيه رصيد نقدي مش صفر، حتى من غير رسايل.
      expect(await db.hasCashToZero(), isTrue);
      expect(await db.clearAllMessages(), 0, reason: 'مفيش رسايل');

      final Map<int, double> after = <int, double>{
        for (final Map<String, dynamic> a in await db.getAccounts())
          a['id'] as int: (a['balance'] as num).toDouble(),
      };
      expect(after[open], 0);
      expect(after[closing], 500, reason: 'المقفول تاريخ، مابيتلمسش');
      expect(
        after[card],
        0,
        reason: 'رصيد الكارت هو اللي عليه (مديونية)، فصفر معناها مفيش مديونية',
      );
      expect(await db.hasCashToZero(), isFalse);
    },
  );

  test('علامة آخر استيراد بتتحرك لوقت المسح', () async {
    final app.DatabaseService db = app.DatabaseService.instance;
    await db.clearAllForTesting();
    await db.addAccount(
      bankName: 'البنك الأهلي المصري - NBE',
      accountType: 'debit_card',
      last4: '4512',
      initialBalance: 1000,
    );
    await db.importSms('NBE', _sms, receivedAt: DateTime(2026, 12, 10, 22, 0));
    final Database raw = await db.database;
    final List<Map<String, Object?>> before = await raw.query(
      'app_meta',
      where: 'key = ?',
      whereArgs: <Object?>[app.DatabaseService.lastInboxImportKey],
    );
    await db.clearAllMessages();
    final List<Map<String, Object?>> after = await raw.query(
      'app_meta',
      where: 'key = ?',
      whereArgs: <Object?>[app.DatabaseService.lastInboxImportKey],
    );
    expect(after, isNotEmpty, reason: 'العلامة موجودة بعد المسح');
    final DateTime? beforeAt = before.isEmpty
        ? null
        : DateTime.tryParse('${before.first['value']}');
    final DateTime afterAt = DateTime.parse('${after.first['value']}');
    if (beforeAt != null) {
      expect(
        afterAt.isAfter(beforeAt) || afterAt.isAtSameMomentAs(beforeAt),
        isTrue,
      );
    }
  });

  testWidgets('الدوسة التانية بعد المسح مابتفتحش حوار', (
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
      // مفيش رسايل خالص: أول دوسة بتقول «مفيش رسايل» ومابتفتحش حوار.
    });
    await tester.pumpWidget(const app.SmartBankTrackerApp());
    Future<void> settle([int frames = 9]) async {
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
    await settle(3);
    final Finder list = find.descendant(
      of: find.byType(SettingsPage),
      matching: find.byType(ListView),
    );
    for (
      var i = 0;
      i < 12 &&
          find.byKey(const Key('settings-clear-messages')).evaluate().isEmpty;
      i++
    ) {
      await tester.drag(list.first, const Offset(0, -240));
      await tester.pump(const Duration(milliseconds: 200));
    }
    await tester.ensureVisible(
      find.byKey(const Key('settings-clear-messages')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('settings-clear-messages')));
    await tester.pump(const Duration(milliseconds: 200));
    await settle(3);
    expect(find.byKey(const Key('clear-messages-dialog')), findsNothing);
    expect(find.textContaining('مفيش رسايل محفوظة'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('الصف موجود، والتأكيد بيقول العدد، والمسح بيمشي', (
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
      await db.addAccount(
        bankName: 'البنك الأهلي المصري - NBE',
        accountType: 'debit_card',
        last4: '4512',
        initialBalance: 1000,
      );
      await db.importSms(
        'NBE',
        _sms,
        receivedAt: DateTime(2026, 12, 10, 22, 0),
      );
    });
    final int expected = (await tester.runAsync(
      () => db.storedMessageCount(),
    ))!;

    await tester.pumpWidget(const app.SmartBankTrackerApp());
    Future<void> settle([int frames = 9]) async {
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
    await settle(3);

    final Finder list = find.descendant(
      of: find.byType(SettingsPage),
      matching: find.byType(ListView),
    );
    for (
      var i = 0;
      i < 12 &&
          find.byKey(const Key('settings-clear-messages')).evaluate().isEmpty;
      i++
    ) {
      await tester.drag(list.first, const Offset(0, -240));
      await tester.pump(const Duration(milliseconds: 200));
    }
    await tester.ensureVisible(
      find.byKey(const Key('settings-clear-messages')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('settings-clear-messages')));
    await tester.pump(const Duration(milliseconds: 200));
    await settle(4);

    expect(find.byKey(const Key('clear-messages-dialog')), findsOneWidget);
    expect(find.textContaining('$expected رسالة محفوظة'), findsOneWidget);
    // الحوار بقى بيقول الاتنين: الرسايل بتروح والأرصدة بترجع صفر.
    expect(find.textContaining('وأرصدة حساباتك هترجع صفر'), findsOneWidget);
    expect(find.textContaining('حساباتك نفسها وخططك'), findsOneWidget);

    await tester.tap(find.byKey(const Key('clear-messages-confirm')));
    await settle(6);
    expect((await tester.runAsync(() => db.getTransactions()))!.length, 0);
    expect((await tester.runAsync(() => db.getAccounts()))!.length, 1);
    await tester.pump(const Duration(seconds: 5));
  });
}
