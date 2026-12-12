// Item 5/9 sweep at a 360dp-wide screen: the emulator script sets
// `wm size 1080x2400` and `wm density 480` before this run, so the app really
// lays out at 360dp instead of the pixel_6 default of 411dp.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;

late IntegrationTestWidgetsFlutterBinding binding;
bool converted = false;
final db = app.DatabaseService.instance;

Future<void> settle(WidgetTester tester,
    {int frames = 8, Duration step = const Duration(milliseconds: 250)}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(step);
  }
}

List<String> visibleTexts(WidgetTester tester) {
  final out = <String>[];
  for (final w in tester.widgetList<Text>(find.byType(Text))) {
    final d = w.data;
    if (d != null && d.trim().isNotEmpty) out.add(d.trim());
  }
  return out;
}

void main() {
  binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('T04b layout at 360dp (items 5, 9)', (tester) async {
    final parts = <String>[];
    try {
      await db.clearAllForTesting();
      await db.addAccount(
          bankName: 'البنك التجاري الدولي - CIB',
          accountType: 'credit_card',
          last4: '6520',
          initialBalance: 48759.50);
      await db.addAccount(
          bankName: 'البنك الأهلي المصري - NBE',
          accountType: 'debit_card',
          last4: '4410',
          initialBalance: 28450);
      await db.addAccount(
          bankName: 'فودافون كاش - VF-Cash',
          accountType: 'wallet',
          last4: '5678',
          initialBalance: 1499);
      app.main();
      await settle(tester);
      for (var i = 0; i < 90; i++) {
        await tester.pump(const Duration(milliseconds: 200));
        if (find.byTooltip('مزامنة رسائل SMS').evaluate().isNotEmpty) break;
      }
      await settle(tester, frames: 8);
      if (!converted) {
        try {
          await binding.convertFlutterSurfaceToImage();
          converted = true;
          await settle(tester);
        } catch (e) {
          print('CONVERT_SURFACE_FAILED: $e');
        }
      }
      final widthDp =
          (tester.view.physicalSize.width / tester.view.devicePixelRatio).round();
      parts.add('items=5,9');
      parts.add('width_dp=$widthDp');
      final ex1 = tester.takeException();
      try {
        await binding.takeScreenshot('t04b-360-home');
        print('SHOT_OK t04b-360-home');
      } catch (e) {
        print('SCREENSHOT_FAILED t04b-360-home: $e');
      }
      await tester.tap(find.text('التحليلات').last);
      await settle(tester, frames: 6);
      final ex2 = tester.takeException();
      try {
        await binding.takeScreenshot('t04b-360-analytics');
        print('SHOT_OK t04b-360-analytics');
      } catch (e) {
        print('SCREENSHOT_FAILED t04b-360-analytics: $e');
      }
      await tester.tap(find.text('الإعدادات').last);
      await settle(tester, frames: 6);
      final ex3 = tester.takeException();
      try {
        await binding.takeScreenshot('t04b-360-dark-settings');
        print('SHOT_OK t04b-360-dark-settings');
      } catch (e) {
        print('SCREENSHOT_FAILED t04b-360-dark-settings: $e');
      }
      await tester.tap(find.byTooltip('تبديل الوضع الليلي والنهاري'));
      await settle(tester, frames: 6);
      await tester.tap(find.text('الرئيسية').last);
      await settle(tester, frames: 6);
      final ex4 = tester.takeException();
      try {
        await binding.takeScreenshot('t04b-360-dark-home');
        print('SHOT_OK t04b-360-dark-home');
      } catch (e) {
        print('SCREENSHOT_FAILED t04b-360-dark-home: $e');
      }
      await tester.tap(find.byTooltip('تبديل الوضع الليلي والنهاري'));
      await settle(tester, frames: 4);
      final clipped = visibleTexts(tester)
          .where((t) => t.contains('...') || t.contains('…'))
          .toList();
      parts.add('errors=${ex1 ?? 'none'}|${ex2 ?? 'none'}|${ex3 ?? 'none'}|${ex4 ?? 'none'}');
      parts.add('ellipsized_texts=${clipped.join('~')}');
      parts.add('status=${(ex1 == null && ex2 == null && ex3 == null && ex4 == null) ? 'PASS' : 'CHECK_SCREENSHOTS'}');
    } catch (e) {
      parts.add('status=ERROR');
      parts.add('error=$e');
    }
    print('RESULT_T04B >>> ${parts.join(' | ')}');
  });
}
