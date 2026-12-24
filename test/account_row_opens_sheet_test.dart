// صف الحساب على 320dp: الضغط على الصف بيفتح شيت الحساب، و«كشف الحساب»
// بقى جوه الشيت مش في الصف نفسه، والأيقونتين (تعديل وحذف) فضلوا في الصف.
// الاختبار بيثبت المسار كامل: صف ← شيت ← كشف الحساب، مش الشكل بس.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_isolation.dart';
import 'shot_helper.dart';

// القنوات اللي الكود بينادي عليها على أندرويد بس؛ على الهوست بترمي
// MissingPluginException. بنسلّمها رد فاضي زي باقي اختبارات الشاشة.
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  setUp(() {
    for (final String name in _mockedChannels) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
              MethodChannel(name), (MethodCall call) async => null);
    }
  });

  testWidgets('صف الحساب بيفتح الشيت، ومن الشيت بنوصل كشف الحساب',
      (WidgetTester tester) async {
    // 411×914: نفس مقاس المحاكي اللي بنقيس عليه. التخطيط عند 320dp
    // مغطّى بلقطة rv-320 في design_review_matrix.
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625; // 411 x 914 logical
    addTearDown(tester.view.reset);

    final app.DatabaseService db = app.DatabaseService.instance;
    late int accountId;
    await tester.runAsync(() async {
      await db.clearAllForTesting();
      // البطاقات بتتعرض في كاروسيل فوق؛ الصفوف (اللي فيها مفتاح account-row)
      // للمحافظ والحسابات. فبنحط بطاقة ومحفظة، والصف بتاع المحفظة.
      await db.addAccount(
        bankName: 'البنك التجاري الدولي - CIB',
        accountType: 'debit_card',
        last4: '4512',
        initialBalance: 5000,
      );
      await db.addAccount(
        bankName: 'فودافون كاش',
        accountType: 'wallet',
        last4: '0101',
        initialBalance: 1500,
      );
      accountId = (await db.getAccounts())
          .firstWhere((a) => a['account_type'] == 'wallet')['id'] as int;
    });

    await tester.pumpWidget(const app.SmartBankTrackerApp());
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 400)));
      for (var f = 0; f < 4; f++) {
        await tester.pump(const Duration(milliseconds: 150));
      }
    }

    // ١) الصف موجود، وفيه أيقونتي التعديل والحذف، ومفيش أيقونة كشف حساب.
    final Finder row = find.byKey(Key('account-row-$accountId'));
    if (row.evaluate().isEmpty) {
      await tester.dragUntilVisible(
        row,
        find.byType(Scrollable).first,
        const Offset(0, -200),
      );
      for (var f = 0; f < 4; f++) {
        await tester.pump(const Duration(milliseconds: 150));
      }
    }
    expect(row, findsOneWidget);
    expect(find.byKey(Key('account-edit-$accountId')), findsOneWidget);
    expect(find.byKey(Key('account-delete-$accountId')), findsOneWidget);
    expect(find.byKey(Key('account-statement-$accountId')), findsNothing);

    // ٢) الضغط على الصف بيفتح شيت الحساب، وفيه «كشف الحساب» واضح.
    await tester.ensureVisible(find.byKey(Key('account-row-$accountId')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key('account-row-$accountId')));
    for (var f = 0; f < 8; f++) {
      await tester.pump(const Duration(milliseconds: 150));
    }
    expect(find.byKey(const Key('account-sheet-statement')), findsOneWidget);
    expect(find.text('كشف الحساب'), findsWidgets);
    expect(find.byKey(const Key('account-sheet-edit')), findsOneWidget);
    expect(find.byKey(const Key('account-sheet-delete')), findsOneWidget);

    // ٣) الضغط على «كشف الحساب» بيفتح شاشة كشف الحساب فعلًا.
    await tester.tap(find.byKey(const Key('account-sheet-statement')));
    for (var f = 0; f < 10; f++) {
      await tester.pump(const Duration(milliseconds: 150));
    }
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 600)));
    for (var f = 0; f < 6; f++) {
      await tester.pump(const Duration(milliseconds: 150));
    }
    // الشيت بيتقفل، والشاشة الجديدة بتحمل عنوانها باسم الحساب.
    expect(find.byKey(const Key('account-sheet-statement')), findsNothing);
    expect(find.textContaining('كشف الحساب ·'), findsOneWidget);
    final int states = find.byKey(const Key('statement-empty')).evaluate().length +
        find.byKey(const Key('statement-list')).evaluate().length +
        find.byKey(const Key('statement-loading')).evaluate().length +
        find.byKey(const Key('statement-error')).evaluate().length;
    expect(states, 1, reason: 'شاشة كشف الحساب لازم تكون في واحدة من حالاتها');

    // مؤقتات الشاشة (تذكير/مزامنة) لازم تتقفل قبل نهاية الاختبار.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 12));
  });
}
