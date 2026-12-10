// Months run right to left, like the rest of the app. A CustomPainter does not
// inherit Directionality, so this is checked on the layout math itself.

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/analytics_charts.dart';

void main() {
  test('month slot 0 is the rightmost bar', () {
    const double width = 300;
    const double slot = 100; // 3 months
    const double barWidth = 56;
    final double first = slotLeftFor(0, slot, barWidth, width);
    final double second = slotLeftFor(1, slot, barWidth, width);
    final double third = slotLeftFor(2, slot, barWidth, width);
    expect(first, greaterThan(second));
    expect(second, greaterThan(third));
    // First bar hugs the right edge, last one the left edge.
    expect(first + barWidth, lessThanOrEqualTo(width));
    expect(third, greaterThanOrEqualTo(0));
    expect(first, 222); // 300 - 100 + 22
  });
}
