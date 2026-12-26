// بند ٥٤ — إضافة وتعديل معاملة يدويًا.
//
// الطريق الحقيقي: شاشة «إضافة حركة» بتحفظ عن طريق DatabaseLedger (مش دفتر
// مزيّف)، وورقة «تفاصيل المعاملة» جوه التطبيق الكامل بتعدّل صف موجود.
//
// اللي بيتأكد بالظبط:
//  - الإضافة: صف واحد في القاعدة بمبلغ 250.50 وعنوان «كافيه النيل» وتصنيف
//    food وحساب CIB 4456، ورصيد الحساب نزل من 10000 لـ 9749.50، والإدخال
//    اتشال من طابور الأوفلاين بعد ما اتسجل.
//  - التعديل: تغيير التصنيف من الورقة بيكتب التصنيف الجديد في نفس الصف،
//    وتغيير اسم المتجر بيكتب الاسم الجديد، والمبلغ مابيتغيّرش.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:smart_bank_tracker_egypt/tracks/ingest_a/add_entry_screen.dart';
import 'package:smart_bank_tracker_egypt/tracks/ingest_a/offline_queue.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../db_isolation.dart';
import '../shot_helper.dart';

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

const String _carrefourSms =
    'Your Credit Card ending with 6520 was used for EGP 1,240.50 at '
    'CARREFOUR EGYPT on 10-DEC-2026 18:20. Available credit limit is EGP 48,759.50.';

void _drain(WidgetTester tester) => drainPlatformExceptions(tester);

Future<void> _settle(WidgetTester tester, {int frames = 8}) async {
  for (var i = 0; i < frames; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 250)),
    );
    await tester.pump(const Duration(milliseconds: 120));
    _drain(tester);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  final app.DatabaseService db = app.DatabaseService.instance;

  setUpAll(() {
    for (final String name in _mockedChannels) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            MethodChannel(name),
            (MethodCall call) async => null,
          );
    }
  });

  testWidgets('إضافة حركة من الشاشة: صف واحد في القاعدة ورصيد الحساب بيقل', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    final Directory queueDir = (await tester.runAsync(
      () => Directory.systemTemp.createTemp('ora_q_'),
    ))!;
    addTearDown(() => queueDir.delete(recursive: true));

    late int accountId;
    await tester.runAsync(() async {
      await db.clearAllForTesting();
      await db.addAccount(
        bankName: 'CIB',
        accountType: 'debit_card',
        last4: '4456',
        initialBalance: 10000,
      );
      accountId = (await db.getAccounts()).first['id'] as int;
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: harnessTheme(Brightness.dark),
        home: OraAddEntryScreen(
          queue: OfflineEntryQueue(
            directory: () async => queueDir,
            now: () => DateTime(2026, 12, 17, 12, 30),
          ),
          isOnline: () async => true,
          now: () => DateTime(2026, 12, 17, 12, 30),
          loadAccounts: () => db.getAccounts(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    // الحسابات بتتقري من القاعدة في زمن حقيقي بعد أول رسم.
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }

    await tester.enterText(find.byKey(const Key('ora-add-amount')), '250.50');
    await tester.enterText(
      find.byKey(const Key('ora-add-title')),
      'كافيه النيل',
    );
    await tester.pump();

    // الحساب: من القائمة المنسدلة الحقيقية اللي بتقرا حسابات القاعدة.
    await tester.tap(find.byType(DropdownButtonFormField<int?>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('CIB • 4456').last);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('ora-add-cat-food')));
    await tester.pump();

    await tester.tap(find.byKey(const Key('ora-add-save')));
    await _settle(tester, frames: 10);

    final List<Map<String, dynamic>> rows = (await tester.runAsync(
      () => db.getTransactions(),
    ))!;
    expect(rows.length, 1, reason: 'حركة واحدة اتسجلت، مش صفر ولا اتنين');
    final Map<String, dynamic> tx = rows.single;
    expect(tx['amount'], closeTo(250.50, 0.001));
    expect(tx['title'], 'كافيه النيل');
    expect(tx['category'], 'food');
    expect(tx['type'], 'debit');
    expect(
      tx['account_id'],
      accountId,
      reason: 'الحركة اتعلقت بالحساب اللي المستخدم اختاره',
    );

    final List<Map<String, dynamic>> accounts = (await tester.runAsync(
      () => db.getAccounts(),
    ))!;
    expect(
      accounts.single['balance'],
      closeTo(9749.50, 0.001),
      reason: 'الرصيد نزل بقيمة الحركة',
    );

    final List<QueuedEntry> queued = (await tester.runAsync(
      () => OfflineEntryQueue(directory: () async => queueDir).all(),
    ))!;
    expect(
      queued,
      isEmpty,
      reason: 'الإدخال اتسجل في القاعدة، فمايفضلش في طابور الأوفلاين',
    );
  });

  testWidgets('تعديل التصنيف واسم المتجر من ورقة التفاصيل بيتكتب في القاعدة', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    await tester.runAsync(() async {
      await db.clearAllForTesting();
      await db.addAccount(
        bankName: 'CIB',
        accountType: 'credit_card',
        last4: '6520',
        initialBalance: 50000,
      );
      await db.importSms(
        'CIB',
        _carrefourSms,
        receivedAt: DateTime(2026, 12, 10, 18, 20),
      );
    });

    await tester.pumpWidget(const app.SmartBankTrackerApp());
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 150)),
    );
    await _settle(tester, frames: 9);

    // افتح تفاصيل المعاملة من الرئيسية.
    await tester.scrollUntilVisible(
      find.textContaining('CARREFOUR'),
      240,
      scrollable: find
          .descendant(
            of: find.byType(ListView).first,
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.textContaining('CARREFOUR'));
    await tester.pumpAndSettle();
    await _settle(tester, frames: 3);
    expect(
      find.text('تفاصيل المعاملة'),
      findsOneWidget,
      reason: 'الورقة اللي فيها التعديل لازم تكون مفتوحة',
    );

    // ١. التصنيف: من «أكل» لـ «صحة».
    final Map<String, dynamic> before = (await tester.runAsync(
      () => db.getTransactions(),
    ))!.single;
    expect(before['category'], isNot('health'));

    await tester.tap(find.byKey(const Key('tx-category-row')));
    await tester.pumpAndSettle();
    await _settle(tester, frames: 2);
    await tester.scrollUntilVisible(
      find.byKey(const Key('tx-category-health')),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tx-category-health')));
    await tester.pumpAndSettle();
    await _settle(tester, frames: 3);

    final Map<String, dynamic> afterCategory = (await tester.runAsync(
      () => db.getTransactions(),
    ))!.single;
    expect(afterCategory['id'], before['id']);
    expect(
      afterCategory['category'],
      'health',
      reason: 'التصنيف اللي اتختار في الورقة هو اللي في القاعدة',
    );

    // ٢. اسم المتجر: من اسم المحلل لاسم كتبه المستخدم.
    await tester.enterText(
      find.byKey(const Key('tx-merchant-field')),
      'سوبر ماركت النيل',
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('tx-merchant-save')));
    await tester.pumpAndSettle();
    await _settle(tester, frames: 3);

    final Map<String, dynamic> afterTitle = (await tester.runAsync(
      () => db.getTransactions(),
    ))!.single;
    expect(afterTitle['title'], 'سوبر ماركت النيل');
    expect(
      afterTitle['amount'],
      closeTo(before['amount'] as double, 0.001),
      reason: 'التعديل غيّر الاسم، مش المبلغ',
    );
  });
}
