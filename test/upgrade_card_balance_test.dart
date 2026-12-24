// الترقية على قاعدة موجودة، مش على جهاز نضيف: في 1.7.1 رصيد الكارت كان
// «الحد الائتماني المتاح» اللي الرسالة بتقوله (main.dart عند الوسم
// test-menu-1.7.1-1007001: `updated = parsed.newAvailableCredit`)، ومن 1.8.0
// بقى «اللي عليه». نفس الرقم بمعنى مقلوب.
//
// الملف اللي بيتفتح هنا بيتبني من الـDDL الحقيقي بتاع الوسم، مش من سكيما
// مكتوبة بإيد: 1.7.1 كان schema 15، و١٦ ضافت جدولين، و١٨ ضاف عمود. السكيما
// بتاعة النهاردة ناقصة حاجات ومش نسخة 15، فاختبار مبني عليها كان هيثبت إن
// الترقية من نسخة مش موجودة شغالة. الجمل في test/fixtures/schema_v15.json
// مأخوذة حرفيًا من onCreate عند الوسم.
//
// كل لمسة للقاعدة هنا جوّه `tester.runAsync`: في اختبار ودجت الزمن وهمي،
// وsqflite شغال على زمن حقيقي — من غير اللفة دي الاختبار بيستنى للأبد.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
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

/// جمل إنشاء الجداول والفهارس والـtriggers زي ما هي في onCreate عند الوسم.
final List<String> _v15Statements = (jsonDecode(
            File('test/fixtures/schema_v15.json').readAsStringSync())
        as List<dynamic>)
    .map((dynamic e) => '$e')
    .toList();

Map<String, dynamic> _byLast4(List<Map<String, dynamic>> rows, String last4) =>
    rows.singleWhere((Map<String, dynamic> a) => a['last4'] == last4);

double _balance(Map<String, dynamic> account) =>
    (account['balance'] as num).toDouble();

/// ملف نسخة 15 حقيقي: نفس الـDDL بتاع 1.7.1 و`user_version` = 15.
Future<Database> _openV15File(String path) =>
    databaseFactory.openDatabase(path,
        options: OpenDatabaseOptions(version: 15, onCreate: (
          Database db,
          int version,
        ) async {
          for (final String statement in _v15Statements) {
            await db.execute(statement);
          }
        }));

/// بيبني ملف 1.7.1 ويحط فيه الحسابات بأعمدة 15 وبس، وبعدين يقفله — عشان
/// `DatabaseService` يفتحه بعد كده والترقية هي اللي تشتغل.
Future<void> _buildV15File(WidgetTester tester, String path,
    List<Map<String, Object?>> accounts) async {
  await tester.runAsync(() async {
    final Database v15 = await _openV15File(path);
    expect(await v15.getVersion(), 15);
    for (final Map<String, Object?> account in accounts) {
      await v15.insert('accounts', account);
    }
    await v15.close();
  });
}


/// السحب الحقيقي في القائمة لحد ما مركز العنصر يدخل الشاشة ويبقى قابلًا
/// للمس. `ensureVisible` ما بيحرّكش القائمة هنا لأن العنصر مبني أصلًا
/// في منطقة الـcacheExtent تحت الطية.
Future<void> _reveal(WidgetTester tester, Finder target, String listKey) async {
  // تمرير محسوب لموضع العنصر نفسه: السحب اليدوي بزخمه كان بيعدّي العنصر
  // وبيكمّل حركة بعد الفحص، فاللمسة بتقع بره الشاشة.
  for (int i = 0; i < 10; i++) {
    final Finder scrollable = find.descendant(
      of: find.byKey(Key(listKey)),
      matching: find.byType(Scrollable),
    );
    if (scrollable.evaluate().isEmpty) return;
    final ScrollPosition position =
        tester.state<ScrollableState>(scrollable.first).position;
    if (target.evaluate().isEmpty) {
      position.jumpTo((position.pixels + 500)
          .clamp(position.minScrollExtent, position.maxScrollExtent));
      await tester.pumpAndSettle();
      continue;
    }
    final Size view = tester.view.physicalSize / tester.view.devicePixelRatio;
    final Offset center = tester.getCenter(target.first);
    if (center.dy > 60 && center.dy < view.height - 60 &&
        target.hitTestable().evaluate().isNotEmpty) {
      return;
    }
    final double next = (position.pixels + center.dy - view.height / 2)
        .clamp(position.minScrollExtent, position.maxScrollExtent);
    if ((next - position.pixels).abs() < 1) return;
    position.jumpTo(next);
    await tester.pumpAndSettle();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late String dbPath;

  setUp(() async {
    await app.DatabaseService.closeSingletonForTesting();
    dbPath = p.join(await getDatabasesPath(), 'smart_wallet_egypt_approved.db');
    for (final String suffix in <String>['', '-wal', '-shm']) {
      final File file = File('$dbPath$suffix');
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
    await _reveal(tester, find.byKey(const Key('home-card-front')), 'home-list');
    await tester.pumpAndSettle();
  }

  testWidgets('كارت بحد معروف: المتاح بيتحول لمديونية، والمعروض هو اللي عليه',
      (WidgetTester tester) async {
    // الحد والمتاح زي ما رسالة البنك بتقولهم: متاح 47,519 من حد 50,000.
    await _buildV15File(tester, dbPath, <Map<String, Object?>>[
      <String, Object?>{
        'bank_name': 'CIB',
        'account_type': 'credit_card',
        'last4': '6520',
        'balance': 47519,
        'credit_limit': 50000,
      },
      <String, Object?>{
        'bank_name': 'NBE',
        'account_type': 'bank_current',
        'last4': '4512',
        'balance': 5000,
      },
      <String, Object?>{
        'bank_name': 'بنك قديم',
        'account_type': 'bank_current',
        'last4': '9999',
        'balance': 9000,
        'closed_at': '2026-01-01T00:00:00.000',
      },
    ]);

    final app.DatabaseService svc = app.DatabaseService.instance;
    final List<Map<String, dynamic>> accounts =
        (await tester.runAsync(() async {
      final Database upgraded = await svc.database;
      expect(await upgraded.getVersion(), 20);
      return svc.getAccounts();
    }))!;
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
    final List<Map<String, dynamic>> afterSms =
        (await tester.runAsync(() => svc.getAccounts()))!;
    expect(_balance(_byLast4(afterSms, '6520')), 5000.0,
        reason: '50,000 − 45,000');

    // التصفير: الأرصدة المفتوحة بترجع صفر، والمقفول مابيتلمسش، والمرة
    // التانية مابتطبّقش حاجة تاني.
    final int cleared = (await tester.runAsync(() => svc.clearAllMessages()))!;
    expect(cleared, greaterThan(0));
    final List<Map<String, dynamic>> afterClear =
        (await tester.runAsync(() => svc.getAccounts()))!;
    expect(_balance(_byLast4(afterClear, '6520')), 0.0);
    expect(_balance(_byLast4(afterClear, '4512')), 0.0);
    expect(_balance(_byLast4(afterClear, '9999')), 9000.0);
    expect(_byLast4(afterClear, '6520')['legacy_available'], 0);
    final int again = (await tester.runAsync(() => svc.clearAllMessages()))!;
    expect(again, 0, reason: 'مفيش رسايل ومفيش رصيد غير صفر: مفيش حاجة تتطبق تاني');
    final List<Map<String, dynamic>> afterAgain =
        (await tester.runAsync(() => svc.getAccounts()))!;
    expect(_balance(_byLast4(afterAgain, '6520')), 0.0);
    expect(_balance(_byLast4(afterAgain, '9999')), 9000.0);
  });

  testWidgets('كارت من غير حد: بيتساب زي ما هو، وبيتعرض بمعناه القديم لحد ما الحد يتسجل',
      (WidgetTester tester) async {
    // ده شكل كل كارت على 1.7.1: الحد عمود موجود في السكيما ومحدش بيكتبه.
    await _buildV15File(tester, dbPath, <Map<String, Object?>>[
      <String, Object?>{
        'bank_name': 'CIB',
        'account_type': 'credit_card',
        'last4': '6520',
        'balance': 12000,
      },
      <String, Object?>{
        'bank_name': 'NBE',
        'account_type': 'bank_current',
        'last4': '4512',
        'balance': 5000,
      },
    ]);

    final app.DatabaseService svc = app.DatabaseService.instance;
    final List<Map<String, dynamic>> accounts =
        (await tester.runAsync(() async {
      final Database upgraded = await svc.database;
      expect(await upgraded.getVersion(), 20);
      return svc.getAccounts();
    }))!;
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
  });

  testWidgets('أول ما الحد يتسجل: الرقم بيتحول لمديونية والشاشة بتسميه باسمه الجديد',
      (WidgetTester tester) async {
    await _buildV15File(tester, dbPath, <Map<String, Object?>>[
      <String, Object?>{
        'bank_name': 'CIB',
        'account_type': 'credit_card',
        'last4': '6520',
        'balance': 12000,
      },
    ]);

    final app.DatabaseService svc = app.DatabaseService.instance;
    final List<Map<String, dynamic>> accounts =
        (await tester.runAsync(() async {
      final Database upgraded = await svc.database;
      expect(await upgraded.getVersion(), 20);
      return svc.getAccounts();
    }))!;
    final int cardId = _byLast4(accounts, '6520')['id'] as int;

    // تسجيل الحد هو اللي بيحوّل الرقم: المديونية = 20,000 − 12,000.
    await tester.runAsync(() => svc.saveAccountCreditLimit(cardId, 20000));
    final Map<String, dynamic> converted =
        _byLast4((await tester.runAsync(() => svc.getAccounts()))!, '6520');
    expect(_balance(converted), 8000.0, reason: '20,000 − 12,000');
    expect(converted['legacy_available'], 0);
    expect(needsCreditLimit(converted), isFalse);

    await boot(tester);
    expect(find.text('المستحق على الكارت'), findsOneWidget);
    expect(find.text('الحد الائتماني المتاح'), findsNothing);
    expect(find.text('8,000.00 ج.م'), findsOneWidget);
    expect(find.text('الحد الائتماني 20,000.00 ج.م'), findsOneWidget);
    expect(find.byKey(const Key('card-needs-limit')), findsNothing);
  });
}
