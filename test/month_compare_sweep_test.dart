import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'month_compare_harness.dart';

String okOr(List<String> overflows) =>
    overflows.isEmpty ? 'ok' : overflows.join(';');

List<String> drain(WidgetTester tester, List<String> captured) {
  final overflows = <String>[];
  for (final s in captured) {
    if (s.contains('overflowed')) {
      final by = RegExp(r'overflowed by ([0-9.]+) pixels').firstMatch(s);
      final where = RegExp(r'(lib/[a-z_]+\.dart:[0-9]+:[0-9]+)').firstMatch(s);
      overflows.add('${by?.group(1) ?? '?'}px@${where?.group(1) ?? '?'}');
    }
  }
  captured.clear();
  while (tester.takeException() != null) {}
  return overflows;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await loadFonts();
  });

  const widths = [280.0, 320.0, 360.0, 411.0, 600.0, 800.0, 840.0];
  const scales = [1.0, 1.3, 2.0];
  const ranges = ['3 شهور', '4 شهور', '6 شهور'];

  for (final w in widths) {
    for (final s in scales) {
      testWidgets('month compare ${w.toInt()} x $s', (tester) async {
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = Size(w, 4000);
        tester.platformDispatcher.textScaleFactorTestValue = s;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

        final captured = <String>[];
        final previous = FlutterError.onError;
        FlutterError.onError = (details) =>
            captured.add(details.exceptionAsString());

        await tester.pumpWidget(harness(dark: false));
        await settle(tester);

        final results = <String>[];
        results.add('${ranges[0]}=${okOr(drain(tester, captured))}');
        for (final r in ranges.skip(1)) {
          final chip = find.text(r);
          if (chip.evaluate().isEmpty) {
            results.add('$r=chip-missing');
            continue;
          }
          await tester.tap(chip);
          await settle(tester);
          results.add('$r=${okOr(drain(tester, captured))}');
        }
        FlutterError.onError = previous;

        print('MCSWEEP w=${w.toInt()} s=$s ${results.join(' ')}');
      });
    }
  }
}
