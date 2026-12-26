// Regression tests for the card tail and merchant in masked-card alerts.
// Built from a real Emirates NBD message the user received on his phone
// (device screenshot, 2026-12-12):
//
//   Valued customer, Your credit card XXX-7655 was charged for EGP463.75
//   on 11/12/26 00:04:32 in My Fawry. Your available limit is now 21821.25.
//
// The app showed the tail as unread and used the bank name as the merchant.
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart';

const String _emiratesNbd =
    'Valued customer, Your credit card XXX-7655 was charged for EGP463.75 '
    'on 11/12/26 00:04:32 in My Fawry. Your available limit is now 21821.25.';

void main() {
  test('masked tail XXX-7655 and the merchant named after the amount', () {
    final ParsedSmsResult? parsed = EgyptSmsParser.parse(
      'EmiratesNBD',
      _emiratesNbd,
    );

    expect(parsed, isNotNull);
    expect(parsed!.amount, 463.75);
    expect(
      parsed.last4Digits,
      '7655',
      reason: 'the masked tail XXX-7655 must still yield the last four digits',
    );
    expect(
      parsed.merchant,
      'My Fawry',
      reason: 'the message names the merchant after the amount',
    );
    expect(parsed.newAvailableCredit, 21821.25);
    expect(parsed.type, 'debit');
  });

  test(
    'a bank name is never used as the merchant when the message names one',
    () {
      final ParsedSmsResult? parsed = EgyptSmsParser.parse(
        'EmiratesNBD',
        _emiratesNbd,
      );

      expect(parsed!.merchant.toLowerCase(), isNot(contains('emirates')));
    },
  );

  // The emulator's canonical injected message: the Arabic «المنتهية بـ 6520»
  // wording must yield the tail, the amount and the merchant.
  test('canonical emulator message with the Arabic ending wording', () {
    const String sms =
        'CIB: تم خصم مبلغ 250.00 EGP من بطاقتك المنتهية بـ 6520 '
        'لدى CARREFOUR. الرصيد المتاح 4750.00 EGP';
    final ParsedSmsResult? parsed = EgyptSmsParser.parse('01012345678', sms);
    expect(parsed, isNotNull);
    expect(parsed!.amount, 250.00);
    expect(parsed.last4Digits, '6520');
    expect(parsed.merchant.toUpperCase(), contains('CARREFOUR'));
    expect(parsed.type, 'debit');
    expect(parsed.newBalance, 4750.00);
  });

  group(
    'merchant is never the bank name when the body names one',
    merchantGuardTests,
  );

  group('masked tail variants', () {
    const Map<String, String> cases = <String, String>{
      'three X and a dash':
          'Your credit card XXX-7655 was charged for EGP 100.00 at CARREFOUR.',
      'asterisks with a dash':
          'Your credit card ***-7655 was charged for EGP 100.00 at CARREFOUR.',
      'dots before the digits':
          'Your credit card ...7655 was charged for EGP 100.00 at CARREFOUR.',
      'four X, no separator':
          'Your credit card XXXX7655 was charged for EGP 100.00 at CARREFOUR.',
      'ending with NNNN':
          'Your card ending with 7655 was charged for EGP 100.00 at CARREFOUR.',
      'ending NNNN':
          'Your card ending 7655 was charged for EGP 100.00 at CARREFOUR.',
      'card ...NNNN': 'Card ...7655 was charged for EGP 100.00 at CARREFOUR.',
      'Arabic masked tail':
          'تم خصم مبلغ 100.00 جم من بطاقتك XXX-7655 لدى كارفور.',
      'Arabic ending with':
          'تم خصم مبلغ 100.00 جم من البطاقة المنتهية بـ 7655 لدى كارفور.',
    };

    cases.forEach((String name, String sms) {
      test(name, () {
        final ParsedSmsResult? parsed = EgyptSmsParser.parse(
          'EmiratesNBD',
          sms,
        );
        expect(parsed, isNotNull, reason: sms);
        expect(parsed!.last4Digits, '7655', reason: sms);
      });
    });
  });
}

// The merchant in the body must never be replaced by the sender's bank name.
// Each row is a message that names a merchant, and the bank name the sender
// would otherwise fall back to.
void merchantGuardTests() {
  const Map<String, List<String>> cases = <String, List<String>>{
    'EmiratesNBD': <String>[
      'Valued customer, Your credit card XXX-7655 was charged for EGP463.75 '
          'on 11/12/26 00:04:32 in My Fawry. Your available limit is now 21821.25.',
      'Your card ending 7655 was charged for EGP 100.00 with TALABAT EGYPT.',
    ],
    'CIB': <String>[
      'Purchase of EGP 350.00 on card ***3321 at TALABAT EGYPT on 10/12/2026 21:05. Avl Bal: EGP 11,010.00.',
      'تم خصم مبلغ 250.00 جم من بطاقتك ***6520 لدى كارفور بتاريخ 11/12/2026.',
      'تم الشراء في أمازون بمبلغ 100.00 جم من بطاقتك 6520.',
    ],
    'NBE': <String>['Card ...4410 was charged for EGP 75.50 at UBER EGYPT.'],
  };

  cases.forEach((String sender, List<String> messages) {
    for (final String sms in messages) {
      test('$sender merchant is not the bank name: $sms', () {
        final ParsedSmsResult? parsed = EgyptSmsParser.parse(sender, sms);
        expect(parsed, isNotNull, reason: sms);
        expect(
          parsed!.merchant.toLowerCase(),
          isNot(equals(sender.toLowerCase())),
          reason:
              'the body names a merchant, so the sender must not be used: $sms',
        );
        expect(parsed.merchant.trim(), isNotEmpty, reason: sms);
      });
    }
  });
}
