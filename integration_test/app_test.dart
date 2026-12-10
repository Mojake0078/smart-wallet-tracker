import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;

Future<void> pumpUntil(
  WidgetTester tester,
  bool Function() condition, {
  Duration timeout = const Duration(seconds: 180),
}) async {
  final end = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 200));
    if (condition()) return;
  }
  throw Exception('timed out waiting for condition');
}

List<String> visibleTexts(WidgetTester tester) {
  final out = <String>[];
  for (final w in tester.widgetList<Text>(find.byType(Text))) {
    final d = w.data;
    if (d != null && d.trim().isNotEmpty) out.add(d.trim());
  }
  return out;
}

Future<void> shot(IntegrationTestWidgetsFlutterBinding binding, String name) async {
  try {
    await binding.takeScreenshot(name);
  } catch (e) {
    print('SCREENSHOT_FAILED $name: $e');
  }
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('1000 message benchmark', (tester) async {
    app.main();
    await tester.pumpAndSettle(const Duration(seconds: 3));
    try {
      await binding.convertFlutterSurfaceToImage();
      await tester.pumpAndSettle();
    } catch (e) {
      print('CONVERT_SURFACE_FAILED: $e');
    }
    await shot(binding, '01-dashboard-before');

    expect(find.byTooltip('اختبار إلزامي لـ 1000 رسالة'), findsOneWidget);
    await tester.tap(find.byTooltip('اختبار إلزامي لـ 1000 رسالة'));
    await pumpUntil(
      tester,
      () => find.text('تقرير الاختبار الإلزامي (1000 رسالة)').evaluate().isNotEmpty,
      timeout: const Duration(seconds: 240),
    );
    await tester.pumpAndSettle();
    final report = visibleTexts(tester);
    print('RESULT_1000 >>> ${report.join(' || ')}');
    await shot(binding, '02-report-1000');
    expect(find.textContaining('إجمالي الرسائل المختبرة'), findsOneWidget);
    expect(find.text('تقرير الاختبار الإلزامي (1000 رسالة)'), findsOneWidget);

    await tester.tap(find.text('تم'));
    await tester.pumpAndSettle();
    await shot(binding, '03-dashboard-after-1000');
  });

  testWidgets('14 scenario simulator', (tester) async {
    expect(find.byTooltip('مُحاكي الرسائل البنكية (14 تجربة)'), findsOneWidget);
    await tester.tap(find.byTooltip('مُحاكي الرسائل البنكية (14 تجربة)'));
    await tester.pumpAndSettle();
    await shot(binding, '04-simulator-list');
    expect(find.text('تشغيل الكل دفعة واحدة'), findsOneWidget);
    await tester.tap(find.text('تشغيل الكل دفعة واحدة'));
    await pumpUntil(
      tester,
      () => visibleTexts(tester).any((t) => t.contains('معاملة صالحة')),
      timeout: const Duration(seconds: 120),
    );
    await tester.pumpAndSettle();
    final res = visibleTexts(tester).where((t) => t.contains('معاملة صالحة')).toList();
    print('RESULT_14 >>> ${res.join(' || ')}');
    await shot(binding, '05-simulator-result');
    expect(res.isNotEmpty, true);
  });

  testWidgets('inbox sync of an injected bank sms', (tester) async {
    final before = visibleTexts(tester);
    print('SYNC_BEFORE >>> ${before.take(8).join(' || ')}');
    expect(find.byTooltip('مزامنة رسائل SMS'), findsOneWidget);
    await tester.tap(find.byTooltip('مزامنة رسائل SMS'));
    await pumpUntil(
      tester,
      () {
        final t = visibleTexts(tester);
        return t.any((x) => x.contains('250')) ||
            t.any((x) => x.contains('CARREFOUR')) ||
            t.any((x) => x.contains('تمت مزامنة'));
      },
      timeout: const Duration(seconds: 90),
    );
    await tester.pumpAndSettle();
    final after = visibleTexts(tester);
    print('SYNC_AFTER >>> ${after.join(' || ')}');
    await shot(binding, '06-after-sync');

    await tester.tap(find.text('المحفظة').last);
    await tester.pumpAndSettle();
    await shot(binding, '07-wallet');
  });
}
