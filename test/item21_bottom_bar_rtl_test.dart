// Is the bottom bar already right-to-left? main.dart wraps `home` in
// Directionality(textDirection: TextDirection.rtl) (line 569) and the bar has
// two items, الرئيسية then المحفظة. This reproduces exactly that and measures
// where each label lands, instead of assuming the widget honours direction.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('الرئيسية sits on the right in an RTL bottom bar', (WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: const SizedBox.shrink(),
          bottomNavigationBar: BottomNavigationBar(
            currentIndex: 0,
            selectedItemColor: const Color(0xFF10B981),
            items: const <BottomNavigationBarItem>[
              BottomNavigationBarItem(icon: Icon(Icons.home_filled), label: 'الرئيسية'),
              BottomNavigationBarItem(icon: Icon(Icons.account_balance_wallet), label: 'المحفظة'),
            ],
          ),
        ),
      ),
    ));
    final Rect home = tester.getRect(find.text('الرئيسية'));
    final Rect wallet = tester.getRect(find.text('المحفظة'));
    debugPrint('BAR home.dx=${home.center.dx.toStringAsFixed(1)} '
        'wallet.dx=${wallet.center.dx.toStringAsFixed(1)} '
        'width=${tester.getSize(find.byType(BottomNavigationBar)).width}');
    expect(home.center.dx, greaterThan(wallet.center.dx),
        reason: 'الرئيسية must be to the right of المحفظة in RTL');
  });
}
