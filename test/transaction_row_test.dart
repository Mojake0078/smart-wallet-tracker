// صف المعاملة نفسه: العنوان من نص الرسالة، السطر التاني ما بيكررش العنوان،
// وشارة البنك لوجو حقيقي بدل كود نصي.
//
// الاختبار بيشتغل على الشجرة الحقيقية للتطبيق (مفيش ويدجت مزيّفة)، لأن الصف
// متبني جوه شاشة الرئيسية.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/app_icons.dart';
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
  'smart_wallet/sms_inbox',
  'smart_wallet/sms_inbox_events',
];

/// الحالات التسعة اللي الشكل النهائي اتعرض بيها على صاحب المشروع.
const List<List<String>> _messages = <List<String>>[
  <String>[
    'NBE',
    'تم خصم مبلغ 2,500.00 جم من حسابك رقم ***4512 بتاريخ 10/12/2026 الساعة 14:30 سحب نقدي من ماكينة ATM فرع الهرم. رصيدك المتاح هو 18,450.00 جم.',
  ],
  <String>[
    'CIB',
    'Your Credit Card ending with 6520 was used for EGP 1,240.50 at CARREFOUR EGYPT on 10-DEC-2026 18:20. Available credit limit is EGP 48,759.50.',
  ],
  <String>[
    'CIB',
    'تم خصم مبلغ EGP 100.00 من حساب ********1234 عبر شبكة المدفوعات اللحظية (IPN) بتاريخ 05-01-2026 14:30 إلى JOHN DOE برقم مرجعي FT26005ABCD3',
  ],
  <String>[
    'NBE',
    'تم إيداع مبلغ 5,000.00 جم في حسابك رقم ***4512 من رقم 01098765432 بتاريخ 12/12/2026. رصيدك المتاح 23,450.00 جم.',
  ],
  <String>[
    'BM',
    'تم خصم مبلغ 640.00 جنيه مصري من حسابك ***3091 سداد فاتورة كهرباء جنوب القاهرة بتاريخ 10/12/2026. رصيدك المتاح 13,560.00 جنيه مصري.',
  ],
  <String>[
    'NBE',
    'تم خصم مبلغ 320.00 جم من حسابك ***4512 سداد فاتورة كهرباء بتاريخ 12/12/2026. رصيدك المتاح 23,130.00 جم.',
  ],
  <String>[
    'NBE',
    'تم إضافة مبلغ 15,000.00 جم إلى حسابك رقم ***4512 بتاريخ 10/12/2026 (تحويل راتب). رصيدك الحالي 33,450.00 جم.',
  ],
  <String>['Mashreq', 'تم خصم مبلغ EGP 120.00 من حسابك # ******3091'],
  <String>[
    'VF-Cash',
    'تم تحويل مبلغ 500.00 جنيه لرقم 01012345678 بنجاح، مصاريف الخدمة 1 جنيه. رصيدك الحالي في فودافون كاش هو 2699.00 جنيه.',
  ],
];

void _drain(WidgetTester tester) => drainPlatformExceptions(tester);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  setUpAll(isolateTestDatabases);

  setUpAll(() async {
    for (final String name in _mockedChannels) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            MethodChannel(name),
            (MethodCall call) async => null,
          );
    }
  });

  testWidgets('the transaction list shows the new labels, the bank logo, and '
      'no repeated subtitle', (WidgetTester tester) async {
    // شاشة طويلة عشان الصفوف التسعة كلها تتبني في نفس اللقطة.
    tester.view.physicalSize = const Size(1080, 9000);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    final app.DatabaseService db = app.DatabaseService.instance;
    await tester.runAsync(() async {
      await db.clearAllForTesting();
      await db.addAccount(
        bankName: 'NBE الأهلي',
        accountType: 'debit_card',
        last4: '4512',
        initialBalance: 23450.00,
      );
      await db.addAccount(
        bankName: 'CIB',
        accountType: 'credit_card',
        last4: '6520',
        initialBalance: 48759.50,
      );
      await db.addAccount(
        bankName: 'بنك مصر',
        accountType: 'credit_card',
        last4: '3091',
        initialBalance: 13560.00,
      );
      await db.addAccount(
        bankName: 'فودافون كاش',
        accountType: 'wallet',
        last4: '0101',
        initialBalance: 2699.00,
      );
      for (final List<String> message in _messages) {
        await db.processIncomingSms(message[0], message[1]);
      }
    });

    await tester.pumpWidget(const app.SmartBankTrackerApp());
    // قراءات الفتح بتمشي على قاعدة حقيقية بعد الرسم؛ بنسيبها تخلص قبل
    // ما الاختبار يقفل الشجرة، وإلا sqflite بيسيب مؤقت ١٠ ثواني شغّال.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 150)),
    );
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 400)),
      );
      for (var frame = 0; frame < 4; frame++) {
        await tester.pump(const Duration(milliseconds: 150));
        _drain(tester);
      }
    }

    // ١. السحب: نوع العملية بس، من غير اسم الفرع.
    expect(find.text('سحب ATM'), findsOneWidget);
    expect(
      find.text('سحب ATM • رسالة SMS'),
      findsNothing,
      reason: 'السطر التاني بيكرر العنوان',
    );
    expect(
      find.textContaining('فرع الهرم'),
      findsNothing,
      reason: 'الفرع مش تاجر ومش المفروض يبقى في العنوان',
    );

    // ٢. الإيداع من رقم: النوع والرقم مع بعض.
    expect(find.text('إيداع من 01098765432'), findsOneWidget);

    // ٣. فاتورة من غير جهة، وفاتورة بجهة.
    expect(find.text('فاتورة كهرباء'), findsOneWidget);
    expect(find.text('كهرباء جنوب القاهرة'), findsOneWidget);

    // ٤. مرتب، وإيداع بطاقة مش في الحالات دي، وخصم من غير اسم.
    expect(find.text('مرتب'), findsOneWidget);
    expect(find.text('خصم من الحساب'), findsOneWidget);
    expect(find.text('تحويل إلى محفظة 01012345678'), findsOneWidget);

    // ٥. اسم تاجر حقيقي زي ما هو، وسطره التاني محتفظ بالتصنيف.
    expect(find.text('CARREFOUR EGYPT'), findsOneWidget);
    expect(find.text('JOHN DOE'), findsOneWidget);
    expect(find.text('أكل • رسالة SMS'), findsOneWidget);

    // ٦. السطر التاني في صفوف النوع: «رسالة SMS» بس.
    expect(find.text('رسالة SMS'), findsWidgets);

    // ٧. شارة البنك: كل بنك ومحفظة على السجل بياخدوا بلاطة لوجو.
    expect(
      find.byKey(const Key('logo-plate-2')),
      findsWidgets,
      reason: 'NBE ليه لوجو في السجل',
    );
    expect(
      find.byKey(const Key('logo-plate-10')),
      findsWidgets,
      reason: 'CIB ليه لوجو في السجل',
    );
    // فودافون كاش بقى لها علامتها الرسمية (101)، فبقت بلاطة لوجو زي الباقي
    // بدل الكود النصي «VFC».
    expect(
      find.byKey(const Key('logo-plate-101')),
      findsWidgets,
      reason: 'فودافون كاش بقى لها لوجو، مش كود نصي',
    );
    expect(
      find.text('VFC'),
      findsNothing,
      reason: 'الكود النصي مش المفروض يظهر بعد ما اللوجو وصل',
    );

    // ٨. السحب بقى على أيقونة تصنيفه، مش «أخرى».
    expect(find.byIcon(AppIcons.coins), findsOneWidget);
  });
}
