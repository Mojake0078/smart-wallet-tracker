// Same 1100 messages, read by both layers: the parser inside lib/main.dart and
// lib/sms_reader_v2.dart. Reports each one side by side so the delta is a
// number per field, not a claim.
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:smart_bank_tracker_egypt/sms_reader_v2.dart';

class Case {
  Case({
    required this.template,
    required this.sender,
    required this.sms,
    required this.expectNull,
    this.amount,
    this.type,
    this.last4,
    this.last4Known = true,
    this.category,
  });

  final String template;
  final String sender;
  final String sms;
  final bool expectNull;
  final double? amount;
  final String? type;
  final String? last4;
  final bool last4Known;
  final String? category;
}

const _cards = <String>['4512', '6520', '3091', '3321', '7740'];
const _merchants = <String>[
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

String _categoryFor(String merchant) {
  final m = merchant.toLowerCase();
  if (m.contains('carrefour') || m.contains('talabat') || m.contains('bim'))
    return 'طعام وبقالة';
  if (m.contains('amazon') ||
      m.contains('zara') ||
      m.contains('noon') ||
      m.contains('ikea')) {
    return 'تسوق واشتراكات';
  }
  if (m.contains('vodafone')) return 'فواتير واتصالات';
  if (m.contains('uber') || m.contains('careem')) return 'مواصلات ووقود';
  return 'مصاريف عامة';
}

List<Case> _build(int perTemplate) {
  final cases = <Case>[];
  for (var i = 0; i < perTemplate; i++) {
    final card = _cards[i % _cards.length];
    final merchant = _merchants[i % _merchants.length];
    final amt = 120.0 + (i % 37) * 35.5;
    final amtText = amt.toStringAsFixed(2);
    final bal = 1000.0 + (i % 11) * 137.25;
    final balText = bal.toStringAsFixed(2);
    final cat = _categoryFor(merchant);

    cases.add(
      Case(
        template: 'T1_ar_debit_card',
        sender: 'NBE',
        sms:
            'تم خصم مبلغ $amtText جم من بطاقتك ***$card لدى $merchant بتاريخ 10/12/2026. رصيدك المتاح $balText جم.',
        expectNull: false,
        amount: amt,
        type: 'debit',
        last4: card,
        category: cat,
      ),
    );
    cases.add(
      Case(
        template: 'T2_ar_credit_salary',
        sender: 'NBE',
        sms:
            'تم إضافة مبلغ $amtText جم إلى حسابك رقم ***$card بتاريخ 10/12/2026 (تحويل راتب). رصيدك الحالي $balText جم.',
        expectNull: false,
        amount: amt,
        type: 'credit',
        last4: card,
        category: 'دخل واسترداد',
      ),
    );
    cases.add(
      Case(
        template: 'T3_en_creditcard',
        sender: 'CIB',
        sms:
            'Your Credit Card ending with $card was used for EGP $amtText at $merchant on 10-DEC-2026 18:20. Available credit limit is EGP $balText.',
        expectNull: false,
        amount: amt,
        type: 'debit',
        last4: card,
        category: cat,
      ),
    );
    cases.add(
      Case(
        template: 'T4_en_glued_currency',
        sender: 'QNB',
        sms:
            'Purchase of EGP$amtText on card ***$card at $merchant on 10/12/2026. Avl Bal: EGP $balText.',
        expectNull: false,
        amount: amt,
        type: 'debit',
        last4: card,
        category: cat,
      ),
    );
    cases.add(
      Case(
        template: 'T5_en_instapay_in',
        sender: 'InstaPay',
        sms:
            'You have received an Instant Transfer of EGP $amtText from sara.m@instapay to your account ***$card on 10/12/2026. Ref: 610948990.',
        expectNull: false,
        amount: amt,
        type: 'credit',
        last4: card,
        category: 'تحويلات',
      ),
    );
    cases.add(
      Case(
        template: 'T6_ar_instapay_out',
        sender: 'InstaPay',
        sms:
            'تم تنفيذ معاملة تحويل لحظي بمبلغ $amtText جم إلى ahmed.ali@instapay بنجاح. رقم المرجع 610948271.',
        expectNull: false,
        amount: amt,
        type: 'debit',
        last4Known: false,
        category: 'تحويلات',
      ),
    );
    cases.add(
      Case(
        template: 'T7_ar_vodafone_cash',
        sender: 'VF-Cash',
        sms:
            'تم تحويل مبلغ $amtText جنيه لرقم 01012345678 بنجاح، مصاريف الخدمة 1 جنيه. رصيدك الحالي في فودافون كاش هو $balText جنيه.',
        expectNull: false,
        amount: amt,
        type: 'debit',
        last4Known: false,
        category: 'تحويلات',
      ),
    );
    cases.add(
      Case(
        template: 'T8_ar_bill_payment',
        sender: 'BM',
        sms:
            'تم خصم مبلغ $amtText جنيه مصري من حسابك ***$card سداد فاتورة كهرباء جنوب القاهرة بتاريخ 10/12/2026. رصيدك المتاح $balText جنيه مصري.',
        expectNull: false,
        amount: amt,
        type: 'debit',
        last4: card,
        category: 'فواتير واتصالات',
      ),
    );
    cases.add(
      Case(
        template: 'T9_otp_must_be_dropped',
        sender: 'NBE',
        sms:
            'رمز التحقق الخاص بك هو ${100000 + i} لإتمام عملية بمبلغ $amtText جم. لا تشارك الرمز مع أحد.',
        expectNull: true,
      ),
    );
    cases.add(
      Case(
        template: 'T10_declined_must_be_dropped',
        sender: 'CIB',
        sms:
            'Declined: Transaction of EGP $amtText on card ***$card at $merchant on 10/12/2026 was declined due to insufficient funds.',
        expectNull: true,
      ),
    );
    final cents = (i % 89) + 10;
    cases.add(
      Case(
        template: 'T11_arabic_indic_digits',
        sender: 'NBE',
        sms:
            'تم خصم مبلغ ٢٥٠٠٫$cents جم من بطاقتك ***$card لدى $merchant بتاريخ 10/12/2026.',
        expectNull: false,
        amount: 2500.0 + cents / 100,
        type: 'debit',
        last4: card,
        category: cat,
      ),
    );
  }
  return cases;
}

class Score {
  int ok = 0;
  int missed = 0;
  int noiseLeaked = 0;
  int noiseDropped = 0;
  int amountWrong = 0;
  int typeWrong = 0;
  int last4Wrong = 0;
  int categoryWrong = 0;
  int get n =>
      ok +
      missed +
      noiseLeaked +
      noiseDropped +
      amountWrong +
      typeWrong +
      last4Wrong +
      categoryWrong;
}

Score _score(
  Case c, {
  double? amount,
  String? type,
  String? last4,
  String? category,
  required bool parsed,
}) {
  final s = Score();
  if (c.expectNull) {
    if (parsed) {
      s.noiseLeaked = 1;
    } else {
      s.noiseDropped = 1;
    }
    return s;
  }
  if (!parsed) {
    s.missed = 1;
    return s;
  }
  var clean = true;
  if (amount == null || (amount - c.amount!).abs() > 0.005) {
    s.amountWrong = 1;
    clean = false;
  }
  if (type != c.type) {
    s.typeWrong = 1;
    clean = false;
  }
  if (c.last4Known && last4 != c.last4) {
    s.last4Wrong = 1;
    clean = false;
  }
  if (category != c.category) {
    s.categoryWrong = 1;
    clean = false;
  }
  if (clean) s.ok = 1;
  return s;
}

void _add(Score into, Score from) {
  into.ok += from.ok;
  into.missed += from.missed;
  into.noiseLeaked += from.noiseLeaked;
  into.noiseDropped += from.noiseDropped;
  into.amountWrong += from.amountWrong;
  into.typeWrong += from.typeWrong;
  into.last4Wrong += from.last4Wrong;
  into.categoryWrong += from.categoryWrong;
}

void main() {
  test('v1 vs v2 on the same 1100 messages', () {
    final cases = _build(100);
    final v1ByTemplate = <String, Score>{};
    final v2ByTemplate = <String, Score>{};
    final v1 = Score();
    final v2 = Score();

    for (final c in cases) {
      final p1 = app.EgyptSmsParser.parse(c.sender, c.sms);
      final s1 = _score(
        c,
        amount: p1?.amount,
        type: p1?.type,
        last4: p1?.last4Digits,
        category: p1?.category,
        parsed: p1 != null,
      );
      _add(v1, s1);
      _add(v1ByTemplate.putIfAbsent(c.template, () => Score()), s1);

      final p2 = SmsReaderV2.parse(c.sender, c.sms);
      final s2 = _score(
        c,
        amount: p2?.amount,
        type: p2?.type,
        last4: p2?.last4Digits,
        category: p2?.category,
        parsed: p2 != null,
      );
      _add(v2, s2);
      _add(v2ByTemplate.putIfAbsent(c.template, () => Score()), s2);
    }

    final templates = v1ByTemplate.keys.toList()..sort();
    for (final t in templates) {
      final a = v1ByTemplate[t]!;
      final b = v2ByTemplate[t]!;
      debugPrint(
        'CMP $t n=${a.n} v1_ok=${a.ok} v1_amount=${a.amountWrong} v1_last4=${a.last4Wrong} v1_cat=${a.categoryWrong} '
        'v1_missed=${a.missed} v1_noise_leak=${a.noiseLeaked} || v2_ok=${b.ok} v2_amount=${b.amountWrong} '
        'v2_last4=${b.last4Wrong} v2_cat=${b.categoryWrong} v2_missed=${b.missed} v2_noise_leak=${b.noiseLeaked}',
      );
    }
    debugPrint(
      'CMP_TOTAL n=${v1.n} v1_fully_correct=${v1.ok} v1_amount_wrong=${v1.amountWrong} v1_last4_wrong=${v1.last4Wrong} '
      'v1_type_wrong=${v1.typeWrong} v1_cat_wrong=${v1.categoryWrong} v1_missed=${v1.missed} v1_noise_leaked=${v1.noiseLeaked} '
      'v1_noise_dropped=${v1.noiseDropped}',
    );
    debugPrint(
      'CMP_TOTAL v2_fully_correct=${v2.ok} v2_amount_wrong=${v2.amountWrong} v2_last4_wrong=${v2.last4Wrong} '
      'v2_type_wrong=${v2.typeWrong} v2_cat_wrong=${v2.categoryWrong} v2_missed=${v2.missed} v2_noise_leaked=${v2.noiseLeaked} '
      'v2_noise_dropped=${v2.noiseDropped}',
    );

    final real = <List<Object?>>[
      [
        'NBE',
        'Your Transfer of EGP 10,000.00 has been deducted from your account 667XXX67XXX07. If you did not initiate this request',
        10000.0,
        'debit',
        null,
      ],
      [
        'CIB',
        'Valued customer, Your credit card XXX-4456 was charged for EGP3399 on 01/12/26 20:34:34 in kargor . Your available limit is now 23002',
        3399.0,
        'debit',
        '4456',
      ],
      [
        'InstaPay',
        'Transfer of EGP 2552.55 has been instantly debited from your account XXX005 through IPN on 04-12-2026 16:04 with Ref. b64h95vb.',
        2552.55,
        'debit',
        null,
      ],
      [
        'BM',
        'Credit Card Payment of EGP 79.65 has been debited from your account 987XXX76XXX06 on 03/12/2026. Account available balance is 15,921.40 EGP',
        79.65,
        'debit',
        null,
      ],
      [
        'InstaPay',
        'Transfer of EGP 2550.00 has been instantly credited to your account XXX006 through IPN on 04-12-2026 15:37 with Ref. 75650519.',
        2550.0,
        'credit',
        null,
      ],
      [
        'NBE',
        'تم إضافة تحويل لحظي لحسابكم رقم 045 بمبلغ 2550.00 جم من hghg yhu jjj رقم مرجعي 533575629075 يوم 12-04 الساعة 16:04 للمزيد اتصل بـ 19623',
        2550.0,
        'credit',
        null,
      ],
    ];
    var v1Real = 0;
    var v2Real = 0;
    for (final r in real) {
      final sender = r[0]! as String;
      final body = r[1]! as String;
      final amount = r[2]! as double;
      final type = r[3]! as String;
      final last4 = r[4];
      final p1 = app.EgyptSmsParser.parse(sender, body);
      final p2 = SmsReaderV2.parse(sender, body);
      final ok1 =
          p1 != null &&
          (p1.amount - amount).abs() < 0.005 &&
          p1.type == type &&
          (last4 == null || p1.last4Digits == last4);
      final ok2 =
          p2 != null &&
          (p2.amount - amount).abs() < 0.005 &&
          p2.type == type &&
          (last4 == null || p2.last4Digits == last4);
      if (ok1) v1Real++;
      if (ok2) v2Real++;
      debugPrint(
        'CMP_REAL v1_ok=$ok1 v2_ok=$ok2 v1=${p1 == null ? 'NULL' : '${p1.amount}/${p1.type}/${p1.last4Digits}/${p1.merchant}'} '
        'v2=${p2 == null ? 'NULL' : '${p2.amount}/${p2.type}/${p2.last4Digits}/${p2.merchant}'} expected=$amount/$type/$last4',
      );
    }
    debugPrint(
      'CMP_REAL_TOTAL n=${real.length} v1_all_fields_correct=$v1Real v2_all_fields_correct=$v2Real',
    );
    expect(
      v2.ok >= v1.ok,
      isTrue,
      reason: 'V2 must not regress against V1; both currently parse the benchmark equally.',
    );
  });
}
