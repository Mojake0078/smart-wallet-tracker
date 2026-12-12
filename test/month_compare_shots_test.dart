import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'month_compare_harness.dart';
import 'shot_helper.dart';

// زي أي لقطة تانية: صورة مرجعية موجودة بتتقارن، وغايبة بتترسم وتتكتب في
// test/failures والاختبار بيفشل باسمها. الصور المرجعية للشاشة دي عمرها ما
// اتكومّتت، فده أول مرة الملف ده بيقارن حاجة فعلًا.
Future<void> _expectGoldenIfPresent(WidgetTester tester, String path) =>
    captureShot(tester, path);

void main() {

  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await loadFonts();
  });

  for (final w in [360.0, 320.0]) {
    testWidgets('month compare $w light', (tester) async {
      const dpr = 2.0;
      tester.view.physicalSize = Size(w * dpr, 820 * dpr);
      tester.view.devicePixelRatio = dpr;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(harness(dark: false));
      await settle(tester);
      await _expectGoldenIfPresent(tester, 'goldens/mc-${w.toInt()}-3.png');

      await tester.tap(find.text('6 شهور'));
      await settle(tester);
      await _expectGoldenIfPresent(tester, 'goldens/mc-${w.toInt()}-6.png');

      await tester.tap(find.text('4 شهور'));
      await settle(tester);
      await _expectGoldenIfPresent(tester, 'goldens/mc-${w.toInt()}-4.png');
    });
  }

  testWidgets('month compare 360 with an empty month', (tester) async {
    const dpr = 2.0;
    tester.view.physicalSize = const Size(360 * dpr, 820 * dpr);
    tester.view.devicePixelRatio = dpr;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(harness(dark: false, transactions: fakeTransactionsWithGap()));
    await settle(tester);
    await tester.tap(find.text('6 شهور'));
    await settle(tester);
    await _expectGoldenIfPresent(tester, 'goldens/mc-360-gap.png');
  });

  testWidgets('month compare 360 dark', (tester) async {
    const dpr = 2.0;
    tester.view.physicalSize = const Size(360 * dpr, 820 * dpr);
    tester.view.devicePixelRatio = dpr;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(harness(dark: true));
    await settle(tester);
    await _expectGoldenIfPresent(tester, 'goldens/mc-360-3-dark.png');

    await tester.tap(find.text('6 شهور'));
    await settle(tester);
    await _expectGoldenIfPresent(tester, 'goldens/mc-360-6-dark.png');
  });
}
