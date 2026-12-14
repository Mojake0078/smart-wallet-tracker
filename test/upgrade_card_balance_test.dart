// الترقية على قاعدة موجودة، مش على جهاز نضيف: في 1.7.1 رصيد الكارت كان
// «الحد الائتماني المتاح» اللي الرسالة بتقوله (main.dart في 1.7.1:
// `updated = parsed.newAvailableCredit`)، ومن 1.7.2 بقى «اللي عليه».
// نفس الرقم بمعنى مقلوب.
//
// الاختبار ده بيبني ملف نسخة 15 (اللي 1.7.1 سابته بالظبط) فيه كارت بحد
// معروف وكارت من غير حد وحساب كاش وحساب مقفول، بيفتحه بالكود الجديد،
// وبيتحقق من الرقم اللي بيتعرض على الشاشة — مش من العمود بس.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/account_types.dart';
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

Map<String, dynamic> _byLast4(List<Map<String, dynamic>> rows, String last4) =>
    rows.singleWhere((Map<String, dynamic> a) => a['last4'] == last4);

double _balance(Map<String, dynamic> account) =>
    (account['balance'] as num).toDouble();

/// بيسيب الملف نسخة 15 بالظبط: نشيل كل حاجة اتضافت بعد كده.
///
/// ١٦ ضافت جدول كتابات الحساب وجدول خصومات الاشتراكات وعمودين تذكير، و١٨
/// ضاف عمود علامة الكارت. ملف 1.7.1 مش فيهم حاجة من دول.
Future<void> _downgradeToV15(Database db) async {
  await db.execute('DROP TABLE IF EXISTS account_tails');
  await db.execute('DROP TABLE IF EXISTS subscription_charges');
  Future<void> dropColumn(String table, String column) async {
    final List<Map<String, Object?>> info =
        await db.rawQuery('PRAGMA table_info($table)');
    final bool present = info.any((Map<String, Object?> r) => r['name'] == column);
    if (present) await db.execute('ALTER TABLE $table DROP COLUMN $column');
  }

  await dropColumn('subscriptions', 'reminder_enabled');
  await dropColumn('subscriptions', 'reminder_days_before');
  await dropColumn('accounts', 'legacy_available');
  await db.rawQuery('PRAGMA user_version = 15');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  setUp(() async {
    await app.DatabaseService.closeSingletonForTesting();
    // كل اختبار بيبدأ من ملف نضيف، وإلا التاني بيلاقي قاعدة الأول.
    final String dir = await getDatabasesPath();
    for (final String suffix in <String>['', '-wal', '-shm']) {
      final File file = File('$dir/smart_wallet_egypt_approved.db$suffix');
      if (file.existsSync()) file.deleteSync();
    }
  });

  Future<void> boot(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    for (final String name in _mockedChannels) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
              MethodChannel(name), (MethodCall call) async => null);
    }
    await tester.pumpWidget(const app.SmartBankTrackerApp());
    for (var i = 0; i < 9; i++) {
      await tester
          .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
      await tester.pump(const Duration(milliseconds: 150));
      drainPlatformExceptions(tester);
    }
    final Finder dismiss = find.byKey(const Key('whats-new-dismiss'));
    if (dismiss.evaluate().isNotEmpty) {
      await tester.tap(dismiss);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }
  }

  testWidgets('كارت بحد معروف: المتاح بيتحول لمديونية، والمعروض هو اللي عليه',
      (WidgetTester tester) async {
    final app.DatabaseService svc = app.DatabaseService.instance;
    final Database db = await svc.database;
    // الحد والمتاح زي ما رسالة البنك بتقولهم: متاح 47,519 من حد 50,000.
    await svc.addAccount(
        bankName: 'CIB',
        accountType: 'credit_card',
        last4: '6520',
        initialBalance: 47519,
        creditLimit: 50000);
    await svc.addAccount(
        bankName: 'NBE',
        accountType: 'bank_current',
        last4: '4512',
        initialBalance: 5000);
    await svc.addAccount(
        bankName: 'بنك قديم',
        accountType: 'bank_current',
        last4: '9999',
        initialBalance: 9000);
    await db.rawUpdate("UPDATE accounts SET closed_at = '2026-01-01T00:00:00.000' "
        "WHERE last4 = '9999'");

    await _downgradeToV15(db);
    await svc.closeForTesting();
    final Database upgraded = await svc.database;
    expect(await upgraded.getVersion(), 18);

    final List<Map<String, dynamic>> accounts = await svc.getAccounts();
    final Map<String, dynamic> card = _byLast4(accounts, '6520');
    expect(_balance(card), 2481.0, reason: 'المديونية = 50,000 − 47,519');
    expect(card['legacy_available'], 0);
    expect(_balance(_byLast4(accounts, '4512')), 5000.0,
        reason: 'الكاش مابيتلمسش');
    expect(_balance(_byLast4(accounts, '9999')), 9000.0,
        reason: 'الحساب المقفول مابيتلمسش');
    expect(_byLast4(accounts, '9999')['closed_at'], isNotNull);

    await boot(tester);
    // المعروض: اللي عليه، والحد في سطر لوحده. مفيش تنبيه حد.
    expect(find.text('المستحق على الكارت'), findsOneWidget);
    expect(find.text('2,481.00 ج.م'), findsOneWidget);
    expect(find.text('الحد الائتماني 50,000.00 ج.م'), findsOneWidget);
    expect(find.byKey(const Key('card-needs-limit')), findsNothing);
    // والرقم القديم (المتاح) مابقاش يظهر على إنه اللي عليه.
    expect(find.text('47,519.00 ج.م'), findsNothing);

    // رسالة جديدة على نفس الملف: المديونية بتتحسب من الحد والمتاح في الرسالة.
    await tester.runAsync(() async {
      expect(
          await svc.processIncomingSms(
              'CIB',
              'Your Credit Card ending with 6520 was used for EGP 1,240.50 at '
                  'CARREFOUR on 14-DEC-2026 18:20. Available credit limit is '
                  'EGP 45,000.00.'),
          isTrue);
    });
    expect(_balance(_byLast4(await svc.getAccounts(), '6520')), 5000.0,
        reason: '50,000 − 45,000');

    // التصفير: الأرصدة المفتوحة بترجع صفر، والمقفول مابيتلمسش، والمرة
    // التانية مابتطبّقش حاجة تاني.
    final int? cleared =
        await tester.runAsync(() => svc.clearAllMessages());
    expect(cleared, greaterThan(0));
    final List<Map<String, dynamic>> afterClear = await svc.getAccounts();
    expect(_balance(_byLast4(afterClear, '6520')), 0.0);
    expect(_balance(_byLast4(afterClear, '4512')), 0.0);
    expect(_balance(_byLast4(afterClear, '9999')), 9000.0);
    expect(_byLast4(afterClear, '6520')['legacy_available'], 0);
    final int? again = await tester.runAsync(() => svc.clearAllMessages());
    expect(again, 0, reason: 'مفيش رسايل ومفيش رصيد غير صفر: مفيش حاجة تتطبق تاني');
    final List<Map<String, dynamic>> afterAgain = await svc.getAccounts();
    expect(_balance(_byLast4(afterAgain, '6520')), 0.0);
    expect(_balance(_byLast4(afterAgain, '9999')), 9000.0);
  });

  testWidgets('كارت من غير حد: بيتساب زي ما هو، وبيتعرض بمعناه القديم لحد ما الحد يتسجل',
      (WidgetTester tester) async {
    final app.DatabaseService svc = app.DatabaseService.instance;
    final Database db = await svc.database;
    // ده شكل كل كارت على 1.7.1: الحد عمود موجود في السكيما ومحدش بيكتبه.
    await svc.addAccount(
        bankName: 'CIB',
        accountType: 'credit_card',
        last4: '6520',
        initialBalance: 12000);
    await svc.addAccount(
        bankName: 'NBE',
        accountType: 'bank_current',
        last4: '4512',
        initialBalance: 5000);

    await _downgradeToV15(db);
    await svc.closeForTesting();
    final Database upgraded = await svc.database;
    expect(await upgraded.getVersion(), 18);

    final List<Map<String, dynamic>> accounts = await svc.getAccounts();
    final Map<String, dynamic> card = _byLast4(accounts, '6520');
    expect(card['credit_limit'], isNull);
    expect(_balance(card), 12000.0, reason: 'مفيش رقم بيتألف من غير حد');
    expect(card['legacy_available'], 1);
    expect(needsCreditLimit(card), isTrue);
    expect(_balance(_byLast4(accounts, '4512')), 5000.0);

    await boot(tester);
    // الرقم بيتعرض باسمه القديم — «الحد الائتماني المتاح» — مش «المستحق»،
    // والتنبيه بيطلب الحد.
    expect(find.text('الحد الائتماني المتاح'), findsOneWidget);
    expect(find.text('المستحق على الكارت'), findsNothing);
    expect(find.text('12,000.00 ج.م'), findsOneWidget);
    expect(find.byKey(const Key('card-needs-limit')), findsOneWidget);

    // أول ما الحد يتسجل: المديونية = الحد − المتاح، والعلامة بتتشال.
    final int cardId = card['id'] as int;
    await tester.runAsync(() => svc.saveAccountCreditLimit(cardId, 20000));
    final Map<String, dynamic> converted =
        _byLast4(await svc.getAccounts(), '6520');
    expect(_balance(converted), 8000.0, reason: '20,000 − 12,000');
    expect(converted['legacy_available'], 0);
    expect(needsCreditLimit(converted), isFalse);

    await tester.pumpWidget(const app.SmartBankTrackerApp());
    for (var i = 0; i < 6; i++) {
      await tester
          .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
      await tester.pump(const Duration(milliseconds: 150));
      drainPlatformExceptions(tester);
    }
    expect(find.text('المستحق على الكارت'), findsOneWidget);
    expect(find.text('الحد الائتماني المتاح'), findsNothing);
    expect(find.text('8,000.00 ج.م'), findsOneWidget);
    expect(find.text('الحد الائتماني 20,000.00 ج.م'), findsOneWidget);
  });
}
