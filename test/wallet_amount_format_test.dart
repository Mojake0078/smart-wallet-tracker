import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/wallet_amount_format.dart';

void main() {
  test('visible amounts group thousands without changing decimals or signs', () {
    expect(formatWalletAmount(999.99), '999.99');
    expect(formatWalletAmount(1000), '1,000.00');
    expect(formatWalletAmount(108278.50), '108,278.50');
    expect(formatWalletAmount(47700), '47,700.00');
    expect(formatWalletAmount(-1200030.25), '-1,200,030.25');
    expect(formatWalletAmount(12320, decimals: 0), '12,320');
    expect(formatWalletAmount(999.9, decimals: 0), '1,000');
    expect(formatWalletAmount(-12320, decimals: 0), '-12,320');
  });
}
