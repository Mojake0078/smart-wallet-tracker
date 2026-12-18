// لقطات شاشة «إضافة حساب أو بطاقة بنكية» في الثيمين.
//
// الرسم من شجرة الواجهة الحقيقية (lib/main.dart) بمحرّك Skia، بمقاس الجهاز
// اللي التطبيق متظبط عليه: 1080×2400 (411×914 منطقي @2.625). مفيش جهاز ولا
// محاكي. الشيب اللي بيتغيّر في اللقطة هو نفس اللي المستخدم بيدوس عليه.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/commitments.dart' show forecastClock;
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:smart_bank_tracker_egypt/app_icons.dart';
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

Future<void> _loadFont(String path, String family) async {
  final Uint8List bytes = File(path).readAsBytesSync();
  final FontLoader loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

Future<void> _settle(WidgetTester tester, {int frames = 8}) async {
  for (int i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 150));
    drainPlatformExceptions(tester);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // ساعة مثبّتة: «باقي ١٥ يوم لآخر الشهر» بيتحسب من «النهاردة»، فلقطة بلا ساعة
  // مثبّتة بتتغيّر كل يوم مع تغيّر التاريخ (الرن اللي فشل: اللقطة فيها ١٥ والرسم ١٤).
  setUp(() => forecastClock = () => DateTime(2026, 12, 17));
  tearDown(() => forecastClock = DateTime.now);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  setUpAll(isolateTestDatabases);

  setUpAll(() async {
    await loadAlexandria();
    for (final String name in _mockedChannels) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(MethodChannel(name), (MethodCall call) async => null);
    }
    final String flutterRoot =
        Platform.environment['FLUTTER_ROOT'] ?? '${Platform.environment['HOME']}/flutter';
    await _loadFont('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf', 'Roboto');
    await _loadFont('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', 'Roboto');
    await _loadFont('$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
        'MaterialIcons');
  });

  testWidgets('شاشة إضافة حساب: الثيمين والنوعين', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const app.SmartBankTrackerApp());
    addTearDown(() {});
    await _settle(tester, frames: 6);
    await pumpRealTime(tester, rounds: 5);
    await _settle(tester, frames: 6);

    Future<void> openSheet() async {
      final List<String> texts = <String>[
        for (final Text w in tester.widgetList<Text>(find.byType(Text)))
          if (w.data != null) w.data!.trim(),
      ];
      debugPrint('TEXTS >>> ${texts.join(' | ')}');
      final Finder add = find.text('إضافة حساب أو بطاقة بنكية');
      expect(add, findsWidgets, reason: 'زر الإضافة مش على الشاشة');
      await tester.ensureVisible(add.first);
      await _settle(tester, frames: 4);
      await tester.tap(add.first);
      await _settle(tester, frames: 10);
    }

    Future<void> pickType(String value) async {
      await tester.tap(find.byKey(Key('account-type-$value')));
      await _settle(tester, frames: 6);
    }

    Future<void> closeSheet() async {
      await tester.tapAt(const Offset(12, 12));
      await _settle(tester, frames: 8);
    }

    await openSheet();
    await captureShot(tester, 'shots/sheet-01-dark-credit.png');
    await pickType('bank_current');
    await captureShot(tester, 'shots/sheet-02-dark-current.png');
    await pickType('wallet');
    await captureShot(tester, 'shots/sheet-03-dark-wallet.png');
    await closeSheet();

    await tester.tap(find.byIcon(AppIcons.sun).first);
    await _settle(tester, frames: 6);

    await openSheet();
    await captureShot(tester, 'shots/sheet-04-light-credit.png');
    await pickType('bank_current');
    await captureShot(tester, 'shots/sheet-05-light-current.png');
    await pickType('wallet');
    await captureShot(tester, 'shots/sheet-06-light-wallet.png');
  });

  // أكتر من كتابة لنفس الحساب: شيب فوق مربع واحد.
  // الحساب «6520» اللي تحت بيتهيّأ قبل فتح الشيت عشان الخبط يبقى حقيقي: رسالة
  // مكتوب فيها «X520» تنفع للاتنين.
  testWidgets('كتابات الحساب في الثيمين', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    await tester.runAsync(() async {
      await app.DatabaseService.instance.addAccount(
        bankName: 'CIB',
        accountType: 'credit_card',
        last4: '6520',
        initialBalance: 12500,
      );
    });

    await tester.pumpWidget(const app.SmartBankTrackerApp());
    await _settle(tester, frames: 6);
    await pumpRealTime(tester, rounds: 5);
    await _settle(tester, frames: 6);

    Future<void> openSheet() async {
      final Finder add = find.text('إضافة حساب أو بطاقة بنكية');
      await tester.ensureVisible(add.first);
      await _settle(tester, frames: 4);
      await tester.tap(add.first);
      await _settle(tester, frames: 10);
      // الحساب الجاري: خانة رصيد واحدة، فالشيت بيسع الكتابات في لقطة واحدة.
      await tester.tap(find.byKey(const Key('account-type-bank_current')));
      await _settle(tester, frames: 6);
    }

    Future<void> closeSheet() async {
      await tester.tapAt(const Offset(12, 12));
      await _settle(tester, frames: 8);
    }

    Future<void> addTail(String value) async {
      await tester.enterText(find.byKey(const Key('account-tail-input')), value);
      FocusManager.instance.primaryFocus?.unfocus();
      await _settle(tester, frames: 4);
      await tester.tap(find.byKey(const Key('account-tail-add')));
      await _settle(tester, frames: 8);
    }

    // كتابة واحدة مسجّلة، والمربع فاضي مستني اللي بعدها.
    await openSheet();
    await addTail('4407');
    await captureShot(tester, 'shots/sheet-07-dark-one-chip.png');
    // تلات كتابات.
    await addTail('X407');
    await addTail('407');
    await captureShot(tester, 'shots/sheet-08-dark-three-chips.png');
    await closeSheet();

    // كتابة بتشبه حساب تاني: بتتسجل عادي، والغموض بيتحل وقت الرسالة.
    await openSheet();
    await addTail('4411');
    await addTail('X520');
    await captureShot(tester, 'shots/sheet-09-dark-overlap-allowed.png');
    // حرف واحد مش كتابة حساب: الخطأ تحت المربع، والشيب مابيتسجلش.
    await tester.enterText(find.byKey(const Key('account-tail-input')), '7');
    FocusManager.instance.primaryFocus?.unfocus();
    await _settle(tester, frames: 4);
    await tester.tap(find.byKey(const Key('account-tail-add')));
    await _settle(tester, frames: 8);
    await captureShot(tester, 'shots/sheet-10-dark-too-short.png');
    await closeSheet();

    await tester.tap(find.byIcon(AppIcons.sun).first);
    await _settle(tester, frames: 6);

    await openSheet();
    await addTail('4407');
    await captureShot(tester, 'shots/sheet-11-light-one-chip.png');
    await addTail('X407');
    await addTail('407');
    await captureShot(tester, 'shots/sheet-12-light-three-chips.png');
    await closeSheet();

    await openSheet();
    await addTail('4411');
    await addTail('X520');
    await captureShot(tester, 'shots/sheet-13-light-overlap-allowed.png');
    await tester.enterText(find.byKey(const Key('account-tail-input')), '7');
    FocusManager.instance.primaryFocus?.unfocus();
    await _settle(tester, frames: 4);
    await tester.tap(find.byKey(const Key('account-tail-add')));
    await _settle(tester, frames: 8);
    await captureShot(tester, 'shots/sheet-14-light-too-short.png');
  });

  // كارت الائتمان بالرقمين: الرصيد اللي عليه والحد، والمتاح بيتحسب تحت.
  testWidgets('المتاح على الكارت بيتحسب', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const app.SmartBankTrackerApp());
    await _settle(tester, frames: 6);
    await pumpRealTime(tester, rounds: 5);
    await _settle(tester, frames: 6);

    Future<void> openSheet() async {
      final Finder add = find.text('إضافة حساب أو بطاقة بنكية');
      await tester.ensureVisible(add.first);
      await _settle(tester, frames: 4);
      await tester.tap(add.first);
      await _settle(tester, frames: 10);
    }

    Future<void> fillMoney() async {
      await tester.enterText(find.byKey(const Key('account-tail-input')), '4411');
      FocusManager.instance.primaryFocus?.unfocus();
      await _settle(tester, frames: 4);
      await tester.tap(find.byKey(const Key('account-tail-add')));
      await _settle(tester, frames: 8);
      await tester.enterText(find.byKey(const Key('account-money')), '12500');
      await tester.enterText(
          find.byKey(const Key('account-credit-limit')), '50000');
      FocusManager.instance.primaryFocus?.unfocus();
      await _settle(tester, frames: 8);
    }

    await openSheet();
    await fillMoney();
    await captureShot(tester, 'shots/sheet-15-dark-credit-available.png');

    await tester.tapAt(const Offset(12, 12));
    await _settle(tester, frames: 8);
    await tester.tap(find.byIcon(AppIcons.sun).first);
    await _settle(tester, frames: 6);
    await openSheet();
    await fillMoney();
    await captureShot(tester, 'shots/sheet-16-light-credit-available.png');
  });
}
