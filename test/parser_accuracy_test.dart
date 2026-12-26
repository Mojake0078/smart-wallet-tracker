// Ground-truth accuracy harness for EgyptSmsParser (lib/main.dart, unchanged).
//
// His own benchmark only counts parsed vs filtered. It never checks whether the
// fields came out right. This one carries the expected amount, direction,
// account ending and category for every message and reports each mismatch
// separately, per template, so one aggregate number cannot hide a failure type.
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_isolation.dart';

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
        // الراتب بقى على تصنيف «راتب» في السجل بعد ما الصف بقى يكتب «مرتب».
        // الدخل نفسه ماتغيّرش، لأن مجاميع الشهر بتتحسب بالنوع مش بالتصنيف.
        category: 'راتب',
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

    // Arabic-Indic digits with the Arabic decimal separator (U+066B).
    const arabicDigits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    final cents = (i % 89) + 10;
    final arAmt = '٢٥٠٠٫$cents';
    cases.add(
      Case(
        template: 'T11_arabic_indic_digits',
        sender: 'NBE',
        sms:
            'تم خصم مبلغ $arAmt جم من بطاقتك ***$card لدى $merchant بتاريخ 10/12/2026.',
        expectNull: false,
        amount: 2500.0 + cents / 100,
        type: 'debit',
        last4: card,
        category: cat,
      ),
    );
    // silence the unused warning for the constant above
    if (arabicDigits.isEmpty) debugPrint('');
  }
  return cases;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  setUpAll(isolateTestDatabases);

  test('parser accuracy against ground truth', () async {
    final cases = _build(100);
    final stats = <String, Map<String, int>>{};
    final examples = <String>[];

    for (final c in cases) {
      final s = stats.putIfAbsent(
        c.template,
        () => <String, int>{
          'n': 0,
          'ok': 0,
          'missed': 0,
          'noise_leaked': 0,
          'noise_dropped': 0,
          'wrong_field': 0,
          'amount_wrong': 0,
          'type_wrong': 0,
          'last4_wrong': 0,
          'category_wrong': 0,
        },
      )!;
      s['n'] = s['n']! + 1;
      final parsed = app.EgyptSmsParser.parse(c.sender, c.sms);

      if (c.expectNull) {
        if (parsed == null) {
          s['noise_dropped'] = s['noise_dropped']! + 1;
        } else {
          s['noise_leaked'] = s['noise_leaked']! + 1;
          if (examples.length < 8)
            examples.add(
              '[${c.template}] noise saved as a transaction: ${c.sms}',
            );
        }
        continue;
      }

      if (parsed == null) {
        s['missed'] = s['missed']! + 1;
        if (examples.length < 8)
          examples.add('[${c.template}] dropped a real transaction: ${c.sms}');
        continue;
      }

      var clean = true;
      if ((parsed.amount - c.amount!).abs() > 0.005) {
        s['amount_wrong'] = s['amount_wrong']! + 1;
        clean = false;
        if (examples.length < 8) {
          examples.add(
            '[${c.template}] amount got ${parsed.amount} expected ${c.amount}: ${c.sms}',
          );
        }
      }
      if (parsed.type != c.type) {
        s['type_wrong'] = s['type_wrong']! + 1;
        clean = false;
        if (examples.length < 8) {
          examples.add(
            '[${c.template}] direction got ${parsed.type} expected ${c.type}: ${c.sms}',
          );
        }
      }
      if (c.last4Known && parsed.last4Digits != c.last4) {
        s['last4_wrong'] = s['last4_wrong']! + 1;
        clean = false;
        if (examples.length < 8) {
          examples.add(
            '[${c.template}] account got ${parsed.last4Digits} expected ${c.last4}: ${c.sms}',
          );
        }
      }
      if (parsed.category != c.category) {
        s['category_wrong'] = s['category_wrong']! + 1;
        clean = false;
        if (examples.length < 8) {
          examples.add(
            '[${c.template}] category got ${parsed.category} expected ${c.category}: ${c.sms}',
          );
        }
      }
      if (clean) {
        s['ok'] = s['ok']! + 1;
      } else {
        s['wrong_field'] = s['wrong_field']! + 1;
      }
    }

    var total = 0;
    var ok = 0;
    var missed = 0;
    var noiseLeaked = 0;
    var noiseDropped = 0;
    var wrongField = 0;
    var amountWrong = 0;
    var typeWrong = 0;
    var last4Wrong = 0;
    var categoryWrong = 0;
    final lines = <String>[];
    stats.forEach((tpl, s) {
      total += s['n']!;
      ok += s['ok']!;
      missed += s['missed']!;
      noiseLeaked += s['noise_leaked']!;
      noiseDropped += s['noise_dropped']!;
      wrongField += s['wrong_field']!;
      amountWrong += s['amount_wrong']!;
      typeWrong += s['type_wrong']!;
      last4Wrong += s['last4_wrong']!;
      categoryWrong += s['category_wrong']!;
      lines.add(
        'ACC_TEMPLATE $tpl n=${s['n']} ok=${s['ok']} wrong_field=${s['wrong_field']} missed=${s['missed']} '
        'noise_leaked=${s['noise_leaked']} noise_dropped=${s['noise_dropped']} '
        'amount_wrong=${s['amount_wrong']} type_wrong=${s['type_wrong']} '
        'last4_wrong=${s['last4_wrong']} category_wrong=${s['category_wrong']}',
      );
    });
    lines.sort();
    for (final l in lines) {
      debugPrint(l);
    }
    debugPrint(
      'ACC_TOTAL n=$total fully_correct=$ok missed=$missed '
      'noise_dropped=$noiseDropped noise_leaked=$noiseLeaked '
      'amount_wrong=$amountWrong type_wrong=$typeWrong '
      'last4_wrong=$last4Wrong category_wrong=$categoryWrong',
    );
    for (final e in examples) {
      debugPrint('ACC_EXAMPLE $e');
    }

    // The six real bank messages he sent on WhatsApp, with the truth read off them.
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
    var realOk = 0;
    for (final r in real) {
      final parsed = app.EgyptSmsParser.parse(r[0]! as String, r[1]! as String);
      final amountOk =
          parsed != null && (parsed.amount - (r[2]! as double)).abs() < 0.005;
      final typeOk = parsed != null && parsed.type == r[3];
      final last4Ok =
          r[4] == null || (parsed != null && parsed.last4Digits == r[4]);
      final all = amountOk && typeOk && last4Ok;
      if (all) realOk++;
      debugPrint(
        'ACC_REAL amount_ok=$amountOk type_ok=$typeOk last4_ok=$last4Ok '
        'got=${parsed == null ? 'NULL' : '${parsed.amount}/${parsed.type}/${parsed.last4Digits}/${parsed.merchant}'} '
        'expected=${r[2]}/${r[3]}/${r[4]}',
      );
    }
    debugPrint('ACC_REAL_TOTAL n=${real.length} all_fields_correct=$realOk');
    expect(
      realOk,
      real.length,
      reason: 'Captured real-world SMS examples must parse correctly.',
    );

    // His own 1000-message benchmark, through the real DB path.
    final db = app.DatabaseService.instance;
    await db.clearAllForTesting();
    final watch = Stopwatch()..start();
    final report = await db.runMandatory1000SmsBenchmark();
    watch.stop();
    debugPrint('ACC_OWN_BENCH $report wall_ms=${watch.elapsedMilliseconds}');
    final rows = await db.getTransactions();
    final accs = await db.getAccounts();
    debugPrint('ACC_OWN_BENCH_DB rows=${rows.length} accounts=${accs.length}');
    // Every case lands in exactly one bucket: right, parsed-but-wrong,
    // dropped-a-real-transaction, noise-saved, noise-dropped.
    expect(ok + wrongField + missed + noiseLeaked + noiseDropped, total);
    expect(
      ok,
      total - noiseDropped,
      reason: 'Every valid generated SMS must match ground truth.',
    );
    expect(missed, 0, reason: 'No generated valid SMS may be missed.');
    expect(
      wrongField,
      0,
      reason: 'No generated valid SMS may have incorrect fields.',
    );
    expect(
      noiseLeaked,
      0,
      reason: 'OTP and declined messages must never be booked.',
    );
    debugPrint(
      'ACC_SUM total=$total ok=$ok wrong_field=$wrongField missed=$missed '
      'noise_leaked=$noiseLeaked noise_dropped=$noiseDropped',
    );
  }, timeout: const Timeout(Duration(minutes: 5)));
}
