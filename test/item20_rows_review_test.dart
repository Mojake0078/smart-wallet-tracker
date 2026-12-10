import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/wallet_account_row.dart';

void main() {
  for (final dark in [true, false]) {
    testWidgets('account rows ${dark ? 'dark' : 'light'} at 360', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 184);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            brightness: dark ? Brightness.dark : Brightness.light,
          ),
          home: Material(
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: const [
                    WalletAccountRow(
                      name: 'بنك مصر',
                      last4: '3091',
                      balance: 47700,
                    ),
                    SizedBox(height: 13),
                    WalletAccountRow(
                      name: 'البنك التجاري الدولي - CIB',
                      last4: '6520',
                      balance: 108278.50,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final row = tester.getRect(find.byType(WalletAccountRow).first);
      final second = tester.getRect(find.byType(WalletAccountRow).last);
      final logo = tester.getRect(
        find.byKey(const Key('account-logo-square')).first,
      );
      final amount = tester.getRect(
        find.byKey(const Key('account-row-amount')).first,
      );
      expect(row.height, 57);
      expect(second.top - row.bottom, 13);
      expect(logo.size, const Size(36, 36));
      expect(logo.center.dx, lessThan(amount.center.dx));
      expect(row.right - amount.right, 13);
      expect(row.contains(amount.topLeft), true);
      expect(find.text('47,700.00 ج.م'), findsOneWidget);
      expect(find.text('108,278.50 ج.م'), findsOneWidget);
      expect(find.byIcon(Icons.account_balance), findsOneWidget);
      expect(find.byType(Image), findsOneWidget);
      final names = find.byKey(const Key('account-row-name'));
      final amounts = find.byKey(const Key('account-row-amount'));
      final logos = find.byKey(const Key('account-logo-square'));
      for (var index = 0; index < 2; index++) {
        final bounds = tester.getRect(find.byType(WalletAccountRow).at(index));
        final nameRect = tester.getRect(names.at(index));
        final amountRect = tester.getRect(amounts.at(index));
        final logoRect = tester.getRect(logos.at(index));
        expect(logoRect.right, lessThan(nameRect.left));
        expect(nameRect.right, lessThan(amountRect.left));
        expect(bounds.inflate(0.01).contains(amountRect.bottomRight), true);
        expect(bounds.inflate(0.01).contains(nameRect.bottomRight), true);
      }
    });
  }
}
