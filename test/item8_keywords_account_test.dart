// Item 8 numbers: do keywords decide expense/income, and which account.
// Compares the reader in lib/sms_reader_v2.dart (which decides direction with
// one credit-hint regex and defaults to debit) against lib/sms_direction.dart
// on the same messages, then exercises lib/account_matcher.dart.
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/account_matcher.dart';
import 'package:smart_bank_tracker_egypt/sms_booking.dart';
import 'package:smart_bank_tracker_egypt/sms_direction.dart';
import 'package:smart_bank_tracker_egypt/sms_reader_v2.dart';

class Case {
  Case(this.name, this.sender, this.sms, this.expect);
  final String name;
  final String sender;
  final String sms;
  final TxDirection expect;
}

const List<String> _cards = <String>['4512', '6520', '3091', '3321', '7740'];
const List<String> _merchants = <String>[
  'CARREFOUR EGYPT',
  'TALABAT EGYPT',
  'AMAZON.EG',
  'VODAFONE EGYPT',
  'UBER EGYPT',
  'ZARA EGYPT',
  'NOON.COM',
  'IKEA EGYPT',
  'CAREEM',
  'BIM',
];

/// The nine real-message shapes from the 1100-message corpus, 100 each = 900.
List<Case> _standard() {
  final out = <Case>[];
  for (var i = 0; i < 100; i++) {
    final card = _cards[i % _cards.length];
    final merchant = _merchants[i % _merchants.length];
    final amt = (120.0 + (i % 37) * 35.5).toStringAsFixed(2);
    final bal = (1000.0 + (i % 11) * 137.25).toStringAsFixed(2);
    out.add(Case('T1_ar_debit_card', 'NBE', 'تم خصم مبلغ $amt جم من بطاقتك ***$card لدى $merchant بتاريخ 10/12/2026. رصيدك المتاح $bal جم.', TxDirection.debit));
    out.add(Case('T2_ar_credit_salary', 'NBE', 'تم إضافة مبلغ $amt جم إلى حسابك رقم ***$card بتاريخ 10/12/2026 (تحويل راتب). رصيدك الحالي $bal جم.', TxDirection.credit));
    out.add(Case('T3_en_creditcard', 'CIB', 'Your Credit Card ending with $card was used for EGP $amt at $merchant on 10-DEC-2026 18:20. Available credit limit is EGP $bal.', TxDirection.debit));
    out.add(Case('T4_en_glued_currency', 'QNB', 'Purchase of EGP$amt on card ***$card at $merchant on 10/12/2026. Avl Bal: EGP $bal.', TxDirection.debit));
    out.add(Case('T5_en_instapay_in', 'InstaPay', 'You have received an Instant Transfer of EGP $amt from sara.m@instapay to your account ***$card on 10/12/2026. Ref: 610948990.', TxDirection.credit));
    out.add(Case('T6_ar_instapay_out', 'InstaPay', 'تم تنفيذ معاملة تحويل لحظي بمبلغ $amt جم إلى ahmed.ali@instapay بنجاح. رقم المرجع 610948271.', TxDirection.debit));
    out.add(Case('T7_ar_vodafone_cash', 'VF-Cash', 'تم تحويل مبلغ $amt جنيه لرقم 01012345678 بنجاح، مصاريف الخدمة 1 جنيه. رصيدك الحالي في فودافون كاش هو $bal جنيه.', TxDirection.debit));
    out.add(Case('T8_ar_bill_payment', 'BM', 'تم خصم مبلغ $amt جنيه مصري من حسابك ***$card سداد فاتورة كهرباء جنوب القاهرة بتاريخ 10/12/2026. رصيدك المتاح $bal جنيه مصري.', TxDirection.debit));
    out.add(Case('T11_arabic_indic_digits', 'NBE', 'تم خصم مبلغ ٢٥٠٠٫${(i % 89) + 10} جم من بطاقتك ***$card لدى $merchant بتاريخ 10/12/2026.', TxDirection.debit));
  }
  return out;
}

/// Hand-written traps: each one is a real phrasing that the single credit-hint
/// regex in sms_reader_v2.dart reads the wrong way, or that it books as an
/// expense when the message is not a transaction at all.
List<Case> _adversarial() => <Case>[
      Case('BM credit-card payment debited', 'BM', 'Credit Card Payment of EGP 79.65 has been debited from your account 987XXX76XXX06 on 03/12/2026. Account available balance is 15,921.40 EGP', TxDirection.debit),
      Case('fees added to the account', 'BM', 'تم إضافة رسوم إدارية 25.00 جم على حسابك ***4456. رصيدك المتاح 1,975.00 جم.', TxDirection.debit),
      Case('future credit, not booked yet', 'NBE', 'سيتم إضافة مبلغ 100.00 جم إلى حسابك خلال 24 ساعة.', TxDirection.unknown),
      Case('hold under settlement', 'CIB', 'تم قيد مبلغ 500.00 جم على حسابك ***4456 تحت التسوية.', TxDirection.unknown),
      Case('refund to card', 'NBE', 'تم رد مبلغ 250.00 جم إلى بطاقتك ***4512.', TxDirection.credit),
      Case('english refund', 'CIB', 'Refund of EGP 320.00 for your purchase at AMAZON.EG has been credited to your card ***3321.', TxDirection.credit),
      Case('salary credited', 'NBE', 'Your salary of EGP 12,000.00 has been credited to account ***7740.', TxDirection.credit),
      Case('debit card used', 'CIB', 'Your debit card ***3091 was used for EGP 99.00 at CARREFOUR EGYPT.', TxDirection.debit),
      Case('cashback added', 'QNB', 'Cashback of EGP 15.00 has been added to your account ***6520.', TxDirection.credit),
      Case('standing order', 'BM', 'Standing order executed: EGP 300.00 debited from account ***4456.', TxDirection.debit),
      Case('bill paid in arabic', 'BM', 'تم سداد فاتورة بمبلغ 400.00 جم من حسابك ***4456.', TxDirection.debit),
      Case('instapay credited', 'InstaPay', 'Transfer of EGP 2550.00 has been instantly credited to your account XXX006 through IPN on 04-12-2026 15:37 with Ref. 75650519.', TxDirection.credit),
      Case('instapay debited', 'InstaPay', 'Transfer of EGP 2552.55 has been instantly debited from your account XXX005 through IPN on 04-12-2026 16:04 with Ref. b64h95vb.', TxDirection.debit),
      Case('nbe arabic incoming', 'NBE', 'تم إضافة تحويل لحظي لحسابكم رقم 045 بمبلغ 2550.00 جم من hghg yhu jjj رقم مرجعي 533575629075 يوم 12-04 الساعة 16:04 للمزيد اتصل بـ 19623', TxDirection.credit),
      Case('transfer to a number', 'VF-Cash', 'تم تحويل مبلغ 500.00 جنيه لرقم 01012345678 بنجاح.', TxDirection.debit),
      Case('transfer to my account from a number', 'VF-Cash', 'تم تحويل مبلغ 500.00 جم إلى حسابك من رقم 01012345678.', TxDirection.credit),
      Case('glued currency purchase', 'QNB', 'Purchase of EGP450.00 on card ***4512 at NOON.COM. Avl Bal: EGP 3,200.00.', TxDirection.debit),
      Case('incoming transfer english', 'NBE', 'Incoming transfer: EGP 1,200.00 received in your account ending 4456.', TxDirection.credit),
      Case('arabic credit limit in the same message', 'CIB', 'تم خصم 250.00 جم من بطاقتك ***4512. الحد الائتماني المتاح 20,000.00 جم.', TxDirection.debit),
      Case('money never arrived', 'NBE', 'Your transfer of EGP 10,000.00 has not been received by the beneficiary.', TxDirection.unknown),
      Case('instapay out to a handle', 'InstaPay', 'تم تنفيذ معاملة تحويل لحظي بمبلغ 750.00 جم إلى ahmed.ali@instapay بنجاح.', TxDirection.debit),
      Case('instapay in from a handle', 'InstaPay', 'You have received an Instant Transfer of EGP 300.00 from sara.m@instapay to your account ***4512.', TxDirection.credit),
      Case('card added, no money', 'NBE', 'تم إضافة بطاقة جديدة تنتهي بـ 4512 إلى حسابك.', TxDirection.unknown),
      Case('card renewal fee', 'BM', 'رسوم تجديد البطاقة 150.00 جم تم خصمها من حسابك ***4456.', TxDirection.debit),
    ];

String? _readerDirection(String sender, String sms) => SmsReaderV2.parse(sender, sms)?.type;

void main() {
  test('direction: 900 standard messages, reader vs keyword engine', () {
    final cases = _standard();
    var readerWrong = 0;
    var engineWrong = 0;
    var engineUnknown = 0;
    for (final c in cases) {
      final reader = _readerDirection(c.sender, c.sms);
      if (reader != c.expect.name) readerWrong++;
      final v = SmsDirection.decide(c.sms);
      if (v.direction != c.expect) {
        engineWrong++;
        debugPrint('DIR_STD_WRONG ${c.name} got=${v.direction.name} want=${c.expect.name} ${v.reason}');
      }
      if (v.direction == TxDirection.unknown) engineUnknown++;
    }
    debugPrint('DIR_STD n=${cases.length} reader_wrong=$readerWrong engine_wrong=$engineWrong engine_unknown=$engineUnknown');
  });

  test('direction: adversarial messages', () {
    final cases = _adversarial();
    var readerWrong = 0;
    var engineWrong = 0;
    for (final c in cases) {
      final reader = _readerDirection(c.sender, c.sms);
      final v = SmsDirection.decide(c.sms);
      if (reader != c.expect.name) {
        readerWrong++;
        debugPrint('DIR_ADV_READER_WRONG ${c.name} reader=$reader want=${c.expect.name}');
      }
      if (v.direction != c.expect) {
        engineWrong++;
        debugPrint('DIR_ADV_ENGINE_WRONG ${c.name} engine=${v.direction.name} want=${c.expect.name} ${v.reason}');
      }
    }
    debugPrint('DIR_ADV n=${cases.length} reader_wrong=$readerWrong engine_wrong=$engineWrong');
  });

  test('account matching: 14 scenarios', () {
    final accounts = <WalletAccount>[
      WalletAccount(id: 'nbe-4512', bankCode: 'NBE', last4: '4512', label: 'الأهلي فيزا'),
      WalletAccount(id: 'cib-4456', bankCode: 'CIB', last4: '4456', label: 'CIB كريدت'),
      WalletAccount(id: 'nbe-4456', bankCode: 'NBE', last4: '4456', kind: 'bank', label: 'الأهلي جاري'),
      WalletAccount(id: 'vf-cash', bankCode: 'VF-CASH', kind: 'vodafone', label: 'فودافون كاش'),
      WalletAccount(id: 'instapay', bankCode: 'INSTAPAY', kind: 'instapay', label: 'إنستاباي'),
      WalletAccount(id: 'bm-9876', bankCode: 'BM', last4: '9876', label: 'بنك مصر'),
      WalletAccount(id: 'nbe-6607', bankCode: 'NBE', last4: '6607', label: 'الأهلي توفير'),
      WalletAccount(id: 'bm-7606', bankCode: 'BM', last4: '7606', label: 'بنك مصر توفير'),
    ];

    void check(String name, BookedTransaction? b, String? wantAccount, MatchMethod wantMethod) {
      final got = b?.account.accountId;
      final method = b?.account.method;
      final ok = got == wantAccount && method == wantMethod;
      debugPrint('ACC ${ok ? 'OK  ' : 'FAIL'} $name -> ${got ?? 'NONE'}/${method?.name} want ${wantAccount ?? 'NONE'}/${wantMethod.name}'
          '${b == null ? ' (message not parsed)' : ' :: ${b.account.reason}'}');
      expect(got, wantAccount, reason: name);
      expect(method, wantMethod, reason: name);
    }

    check('CIB card 4456', SmsBooking.read('CIB', 'Valued customer, Your credit card XXX-4456 was charged for EGP3399 on 01/12/26 20:34:34 in kargor . Your available limit is now 23002', accounts), 'cib-4456', MatchMethod.last4AndBank);
    check('NBE card 4456', SmsBooking.read('NBE', 'تم خصم مبلغ 100.00 جم من بطاقتك ***4456 بتاريخ 10/12/2026.', accounts), 'nbe-4456', MatchMethod.last4AndBank);
    check('4456 with no bank', SmsBooking.read('BANK', 'تم خصم مبلغ 100.00 جم من حسابك ***4456.', accounts), null, MatchMethod.none);
    check('vodafone cash', SmsBooking.read('VF-Cash', 'تم تحويل مبلغ 100.00 جنيه لرقم 01012345678 بنجاح، رصيدك الحالي في فودافون كاش هو 500.00 جنيه.', accounts), 'vf-cash', MatchMethod.wallet);
    check('instapay in', SmsBooking.read('InstaPay', 'Transfer of EGP 2550.00 has been instantly credited to your account XXX006 through IPN on 04-12-2026 15:37 with Ref. 75650519.', accounts), 'instapay', MatchMethod.wallet);
    check('nbe 4512', SmsBooking.read('NBE', 'تم خصم مبلغ 250.00 جم من بطاقتك ***4512.', accounts), 'nbe-4512', MatchMethod.last4AndBank);
    check('bm 9876', SmsBooking.read('BM', 'تم خصم مبلغ 300.00 جم من بطاقتك ***9876.', accounts), 'bm-9876', MatchMethod.last4AndBank);
    check('unknown 1234', SmsBooking.read('NBE', 'تم خصم مبلغ 300.00 جم من بطاقتك ***1234.', accounts), null, MatchMethod.none);
    check('bank label differs', SmsBooking.read('CIB', 'تم خصم مبلغ 300.00 جم من بطاقتك ***9876.', accounts), 'bm-9876', MatchMethod.last4);
    check('no identifiers, 6 accounts', SmsBooking.read('BM', 'تم خصم مبلغ 300.00 جم اليوم. رصيدك المتاح 1,000.00 جم.', accounts), null, MatchMethod.none);
    check('single account fallback', SmsBooking.read('BM', 'تم خصم مبلغ 300.00 جم اليوم. رصيدك المتاح 1,000.00 جم.', <WalletAccount>[accounts.first]), 'nbe-4512', MatchMethod.singleAccount);
    check('instapay but none registered', SmsBooking.read('InstaPay', 'Transfer of EGP 2550.00 has been instantly credited to your account XXX006 through IPN.', <WalletAccount>[accounts.first]), null, MatchMethod.none);
    check('nbe english transfer, masked account', SmsBooking.read('NBE', 'Your Transfer of EGP 10,000.00 has been deducted from your account 667XXX67XXX07. If you did not initiate this request', accounts), 'nbe-6607', MatchMethod.maskedTail);
    check('bm credit card payment, masked account', SmsBooking.read('BM', 'Credit Card Payment of EGP 79.65 has been debited from your account 987XXX76XXX06 on 03/12/2026. Account available balance is 15,921.40 EGP', accounts), 'bm-7606', MatchMethod.maskedTail);
    check('masked tail shared by two accounts', SmsBooking.read('NBE', 'تم خصم مبلغ 100.00 جم من حسابك 667XXX67XXX07.', <WalletAccount>[...accounts, WalletAccount(id: 'nbe-9907', bankCode: 'NBE', last4: '9907')]), null, MatchMethod.none);
  });

  test('end to end: the six real messages, booked', () {
    final accounts = <WalletAccount>[
      WalletAccount(id: 'nbe-4512', bankCode: 'NBE', last4: '4512'),
      WalletAccount(id: 'cib-4456', bankCode: 'CIB', last4: '4456'),
      WalletAccount(id: 'bm-9876', bankCode: 'BM', last4: '9876'),
      WalletAccount(id: 'instapay', bankCode: 'INSTAPAY', kind: 'instapay'),
      WalletAccount(id: 'vf-cash', bankCode: 'VF-CASH', kind: 'vodafone'),
    ];
    const real = <List<String>>[
      ['NBE', 'Your Transfer of EGP 10,000.00 has been deducted from your account 667XXX67XXX07. If you did not initiate this request'],
      ['CIB', 'Valued customer, Your credit card XXX-4456 was charged for EGP3399 on 01/12/26 20:34:34 in kargor . Your available limit is now 23002'],
      ['InstaPay', 'Transfer of EGP 2552.55 has been instantly debited from your account XXX005 through IPN on 04-12-2026 16:04 with Ref. b64h95vb.'],
      ['BM', 'Credit Card Payment of EGP 79.65 has been debited from your account 987XXX76XXX06 on 03/12/2026. Account available balance is 15,921.40 EGP'],
      ['InstaPay', 'Transfer of EGP 2550.00 has been instantly credited to your account XXX006 through IPN on 04-12-2026 15:37 with Ref. 75650519.'],
      ['NBE', 'تم إضافة تحويل لحظي لحسابكم رقم 045 بمبلغ 2550.00 جم من hghg yhu jjj رقم مرجعي 533575629075 يوم 12-04 الساعة 16:04 للمزيد اتصل بـ 19623'],
    ];
    for (final r in real) {
      final b = SmsBooking.read(r[0], r[1], accounts);
      debugPrint('BOOK ${r[0]} :: $b :: evidence=${b?.direction.evidence.map((DirectionEvidence e) => e.rule).join(',')}');
      expect(b, isNotNull);
    }
  });
}
