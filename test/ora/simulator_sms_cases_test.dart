import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart';
import 'package:smart_bank_tracker_egypt/ora/simulator/simulator_sms_cases.dart';

Map<String, String> _fixture(String id) =>
    simulatorSmsCases.singleWhere((item) => item['id'] == id);

ParsedSmsResult? _parse(String id) {
  final item = _fixture(id);
  return EgyptSmsParser.parse(item['sender']!, item['sms']!);
}

void main() {
  test('all bundled cases have unique IDs and are listed in the inventory', () {
    final ids = simulatorSmsCases.map((item) => item['id']!);
    expect(ids.toSet(), hasLength(simulatorSmsCases.length));
    expect(simulatorSmsCases, hasLength(greaterThanOrEqualTo(19)));
    for (final item in simulatorSmsCases) {
      for (final key in ['id', 'label', 'sender', 'sms']) {
        expect(item[key], isNot(isEmpty));
      }
    }
    final inventory = File('docs/sms-simulator-cases.md').readAsStringSync();
    final documented = RegExp(
      r'^\| `([a-z0-9-]+)` \|',
      multiLine: true,
    ).allMatches(inventory).map((match) => match.group(1));
    expect(documented, orderedEquals(ids));
  });

  test('OTP and declined purchase must not become movements', () {
    expect(_parse('otp'), isNull);
    expect(_parse('declined-card-purchase'), isNull);
  });

  test('outgoing bank IPN retains bank, masked tail, direction and time', () {
    final result = _parse('ipn-bank-outgoing-masked')!;
    expect(result.bankCode, 'CIB');
    expect(result.amount, 255.50);
    expect(result.type, 'debit');
    expect(result.last4Digits, 'X675');
    expect(result.reference, 'simipn15');
    expect(result.eventAt, DateTime(2026, 12, 16, 11, 20));
    expect(result.category, 'تحويلات');
  });

  test('incoming bank IPN retains its separate direction and reference', () {
    final result = _parse('ipn-bank-incoming')!;
    expect(result.bankCode, 'NBE');
    expect(result.amount, 325.75);
    expect(result.type, 'credit');
    expect(result.last4Digits, '6062');
    expect(result.reference, 'simipn16');
    expect(result.category, 'تحويلات');
  });

  test('Arabic debit without a merchant takes the debit, not its balance', () {
    final result = _parse('direct-debit-ar')!;
    expect(result.amount, 25.50);
    expect(result.newBalance, 974.50);
    expect(result.type, 'debit');
    expect(result.last4Digits, '8063');
    expect(result.eventAt, DateTime(2026, 12, 16, 12, 40));
  });

  test(
    'salary and Uber are distinct events, same date and account, in order',
    () {
      final salary = _parse('timeline-salary')!;
      final uber = _parse('timeline-uber')!;
      expect(salary.type, 'credit');
      expect(salary.amount, 12250);
      expect(salary.eventAt, DateTime(2026, 12, 17, 9, 15));
      expect(uber.type, 'debit');
      expect(uber.amount, 84.25);
      expect(uber.merchant.toUpperCase(), contains('UBER'));
      expect(uber.eventAt, DateTime(2026, 12, 17, 9, 41));
      expect(uber.eventAt!.isAfter(salary.eventAt!), isTrue);
      expect(salary.last4Digits, '6062');
      expect(uber.last4Digits, salary.last4Digits);
      expect(uber.bankCode, salary.bankCode);
    },
  );
}
