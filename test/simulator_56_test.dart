import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart';

/// The simulator set: 50 messages over the 25 types, then six deliberately awkward ones.
///
/// Each row carries its sender, because the app identifies the bank from the sender and not
/// from the body. Every case states what the app must do with it, nulls included.
///
/// The last field is where the message came from: «real-derived» for a message whose shape
/// came from his own phone, «written» for one written here to cover a format. Nothing is
/// labelled «real»: the bodies are not his messages, and a label that says otherwise would
/// be a claim the data cannot support.
void main() {
  String kindOf(ParsedSmsResult? r) {
    if (r == null) return 'none';
    if (r.isInternal) return 'internal';
    return r.type == 'credit' ? 'income' : 'spend';
  }

  final cases = <List<Object?>>[
    [
      's01-transfer-debit-ar',
      'CIB',
      'بنك مصر: تم تحويل مبلغ 1,000.00 ج.م من حسابك 1234 إلى 01012345678 بتاريخ 12/12/2026. رصيدك المتاح 4,500.00 ج.م',
      'spend',
      1000.0,
      'written',
    ],
    [
      's01-transfer-debit-en',
      'CIB',
      'Your Transfer of EGP 10,000.00 has been deducted from your account 667XXX67XXX07. If you did not initiate this request',
      'spend',
      10000.0,
      'real-derived',
    ],
    [
      's02-transfer-credit-ar',
      'NBE',
      'تم إضافة تحويل لحظي لحسابكم رقم 045 بمبلغ 2550.00 جم من AHMED SAMIR رقم مرجعي 533575629075 يوم 12-04 الساعة 16:04 للمزيد اتصل بـ 19623',
      'income',
      2550.0,
      'real-derived',
    ],
    [
      's02-transfer-credit-en',
      'NBE',
      'Transfer of EGP 2550.00 has been instantly credited to your account XXX006 through IPN on 04-12-2026 15:37 with Ref. 75650519.',
      'income',
      2550.0,
      'real-derived',
    ],
    [
      's03-instapay-debit-ar',
      'InstaPay',
      'InstaPay: تم تحويل 750.00 ج.م من حسابك إلى AHMED عبر إنستاباي. رقم المرجع 123456789',
      'spend',
      750.0,
      'written',
    ],
    [
      's03-instapay-debit-en',
      'InstaPay',
      '.Transfer of EGP 2552.55 has been instantly debited from your account XXX005 through IPN on 04-12-2026 16:04 with Ref. b64h95vb.',
      'spend',
      2552.55,
      'real-derived',
    ],
    [
      's04-transfer-fee-ar',
      'BM',
      'بنك مصر: تم تحويل 500.00 ج.م برسوم 5.00 ج.م من حسابك 1234. رصيدك 3,000.00 ج.م',
      'spend',
      500.0,
      'written',
    ],
    [
      's04-transfer-fee-en',
      'BM',
      'Transfer of EGP 500.00 plus fee EGP 5.00 from your account 1234',
      'spend',
      500.0,
      'written',
    ],
    [
      's05-gov-transfer-ar',
      'BM',
      'بنك مصر: تحويل لمحافظة القاهرة بمبلغ 300.00 ج.م برسوم 10.00 ج.م من حسابك 1234',
      'spend',
      300.0,
      'written',
    ],
    [
      's05-gov-transfer-en',
      'BM',
      'Banque Misr: Governorate transfer of EGP 300.00 plus fees EGP 10.00 from your account 1234',
      'spend',
      300.0,
      'written',
    ],
    [
      's06-wallet-credit-ar',
      'VF-Cash',
      'فودافون كاش: تم استلام 200.00 ج.م من 01012345678. رصيدك الحالي 350.00 ج.م',
      'income',
      200.0,
      'written',
    ],
    [
      's06-wallet-credit-en',
      'VF-Cash',
      'Vodafone Cash: You have received EGP 200.00 from 01012345678. Current balance EGP 350.00',
      'income',
      200.0,
      'written',
    ],
    [
      's07-wallet-debit-ar',
      'VF-Cash',
      'فودافون كاش: تم خصم 25 جنيه لشراء باقة. رصيدك 75 جنيه',
      'spend',
      25.0,
      'written',
    ],
    [
      's07-wallet-debit-en',
      'VF-Cash',
      'Vodafone Cash: EGP 25.00 was debited for a bundle purchase. Current balance EGP 75.00',
      'spend',
      25.0,
      'written',
    ],
    [
      's08-wallet-balance-ar',
      'VF-Cash',
      'فودافون كاش: رصيدك الحالي 125.50 ج.م',
      'none',
      null,
      'written',
    ],
    [
      's08-wallet-balance-en',
      'VF-Cash',
      'Vodafone Cash: Your current balance is EGP 125.50',
      'none',
      null,
      'written',
    ],
    [
      's09-store-purchase-ar',
      'BM',
      'بنك مصر: عملية شراء بمبلغ 89.50 ج.م من بطاقتك *1234 لدى TALABAT. الرصيد 1,200 ج.م',
      'spend',
      89.5,
      'written',
    ],
    [
      's09-store-purchase-en',
      'BM',
      'Purchase of EGP 250.00 on card ending 1234 at CARREFOUR',
      'spend',
      250.0,
      'real-derived',
    ],
    [
      's10-online-purchase-ar',
      'CIB',
      'CIB: تم خصم 300.00 EGP في AMAZON EG. رصيدك 900 EGP',
      'spend',
      300.0,
      'written',
    ],
    [
      's10-online-purchase-en',
      'CIB',
      'Valued customer, Your credit card XXX-4456 was charged for EGP3399 on 01/12/26 20:34:34 in kargor . Your available limit is now 23002',
      'spend',
      3399.0,
      'real-derived',
    ],
    [
      's11-card-used-ar',
      'CIB',
      'تم استخدام بطاقتك الائتمانية المنتهية بـ 8891 بمبلغ 1,240.50 جم لدى CARREFOUR EGYPT بتاريخ 10/12/2026. الرصيد المتاح بالبطاقة 28,759.50 جم.',
      'spend',
      1240.5,
      'written',
    ],
    [
      's11-card-used-en',
      'CIB',
      'Your Credit Card ending with 8891 was used for EGP 1,240.50 at CARREFOUR EGYPT on 10/12/2026 18:20. Available credit limit is EGP 28,759.50.',
      'spend',
      1240.5,
      'written',
    ],
    [
      's12-atm-ar',
      'NBE',
      'بنك مصر: تم سحب مبلغ 2000 جنيه من ماكينة ATM بتاريخ 01/11/2025 رقم العملية 123456',
      'spend',
      2000.0,
      'written',
    ],
    [
      's12-atm-en',
      'NBE',
      'Debit Alert: EGP 2,500.00 has been debited from your account ***4512 on 10/12/2026 14:30 for ATM Cash Withdrawal at Haram Br. Available balance is EGP 18,450.00.',
      'spend',
      2500.0,
      'written',
    ],
    [
      's13-cash-deposit-ar',
      'NBE',
      'تم إيداع مبلغ 5,000.00 ج.م نقداً في حسابك 1234. رصيدك الحالي 9,500.00 ج.م',
      'income',
      5000.0,
      'written',
    ],
    [
      's13-cash-deposit-en',
      'NBE',
      'Cash deposit of EGP 5,000.00 to your account 1234 has been completed. Available balance EGP 9,500.00',
      'income',
      5000.0,
      'written',
    ],
    [
      's14-subscription-ar',
      'CIB',
      'CIB: تم خصم 199.00 ج.م اشتراك شهري (NETFLIX) من بطاقتك المنتهية بـ 4321',
      'spend',
      199.0,
      'written',
    ],
    [
      's14-subscription-en',
      'CIB',
      'Your card ending 4321 was debited EGP 199.00 for your NETFLIX subscription',
      'spend',
      199.0,
      'written',
    ],
    [
      's15-bills-ar',
      'BM',
      'Fawry: تم دفع 200 جنيه فاتورة كهرباء',
      'spend',
      200.0,
      'written',
    ],
    [
      's15-bills-en',
      'BM',
      'Payment of EGP 450.00 to VODAFONE was successful using card ending 1234. Available balance EGP 1,100.00',
      'spend',
      450.0,
      'written',
    ],
    [
      's16-refund-ar',
      'CIB',
      'تم رد مبلغ 450.00 جم إلى بطاقتك المنتهية بـ 8891 من التاجر NOON.COM بتاريخ 10/12/2026. الرصيد المتاح بالبطاقة هو 29,209.50 جم.',
      'income',
      450.0,
      'real-derived',
    ],
    [
      's16-refund-en',
      'CIB',
      'Refund Alert: EGP 450.00 from NOON.COM has been credited back to your card ending with 8891 on 10/12/2026. Available balance is EGP 29,209.50.',
      'income',
      450.0,
      'written',
    ],
    [
      's17-reversal-ar',
      'CIB',
      'تم عكس عملية بمبلغ 250.00 ج.م على بطاقتك المنتهية بـ 4321. رصيدك الحالي 3,500.00 ج.م',
      'income',
      250.0,
      'written',
    ],
    [
      's17-reversal-en',
      'CIB',
      'Reversal: EGP 250.00 has been reversed to your card ending 4321. Available balance EGP 3,500.00',
      'income',
      250.0,
      'written',
    ],
    [
      's18-declined-pin-ar',
      'CIB',
      'تم رفض معاملتك بمبلغ 800.00 جم على بطاقة ***8891 بتاريخ 10/12/2026 بسبب إدخال الرقم السري بشكل خاطئ. يرجى المحاولة مرة أخرى أو مراجعة التطبيق.',
      'none',
      null,
      'written',
    ],
    [
      's18-declined-pin-en',
      'CIB',
      'Your transaction of EGP 800.00 on card ***8891 on 10/12/2026 was declined due to an invalid PIN. Please try again carefully.',
      'none',
      null,
      'written',
    ],
    [
      's19-declined-funds-ar',
      'CIB',
      'تم رفض عملية الشراء بمبلغ 5,000.00 جم على بطاقتك ***3321 لدى IKEA EGYPT بتاريخ 10/12/2026 لعدم كفاية الرصيد. لمزيد من التفاصيل يرجى الاتصال بـ 19000.',
      'none',
      null,
      'written',
    ],
    [
      's19-declined-funds-en',
      'CIB',
      'Declined: Transaction of EGP 5,000.00 on card ***3321 at IKEA EGYPT on 10/12/2026 was declined due to insufficient funds. For help call 19000',
      'none',
      null,
      'written',
    ],
    [
      's20-salary-ar',
      'NBE',
      'تم إضافة مبلغ 15,000.00 جم إلى حسابك رقم ***4512 بتاريخ 10/12/2026 الساعة 09:15 (تحويل راتب). رصيدك الحالي هو 33,450.00 جم.',
      'income',
      15000.0,
      'written',
    ],
    [
      's20-salary-en',
      'NBE',
      'Credit Alert: EGP 15,000.00 has been credited to your account ***4512 on 10/12/2026 09:15 (Salary Transfer). Current balance is EGP 33,450.00',
      'income',
      15000.0,
      'written',
    ],
    [
      's21-bank-fees-ar',
      'BM',
      'بنك مصر: تم خصم رسوم إدارة الحساب 25.00 ج.م من حسابك 1234',
      'spend',
      25.0,
      'written',
    ],
    [
      's21-bank-fees-en',
      'BM',
      'Bank charges of EGP 25.00 have been debited from your account 1234',
      'spend',
      25.0,
      'written',
    ],
    [
      's22-internal-transfer-ar',
      'CIB',
      'تحويل بين حساباتك: تم تحويل 1,000 جنيه',
      'internal',
      1000.0,
      'written',
    ],
    [
      's22-internal-transfer-en',
      'CIB',
      'Transfer of EGP 300.00 to your account completed',
      'internal',
      300.0,
      'written',
    ],
    [
      's23-mobile-topup-ar',
      'VF-Cash',
      'فودافون كاش: تم شحن رصيد 50.00 ج.م لرقم 01012345678',
      'spend',
      50.0,
      'written',
    ],
    [
      's23-mobile-topup-en',
      'VF-Cash',
      'Top-up of EGP 50.00 to 01012345678 was successful',
      'spend',
      50.0,
      'written',
    ],
    [
      's24-card-payment-received-ar',
      'CIB',
      'عزيزي العميل، تم استلام دفعة سداد بمبلغ 6,500.00 جم لبطاقتك الائتمانية ***8891 بتاريخ 10/12/2026. الحد الائتماني المتاح حاليًا 35,000.00 جم. نشكركم لالتزامكم.',
      'internal',
      6500.0,
      'written',
    ],
    [
      's24-card-payment-received-en',
      'CIB',
      'Dear Customer, payment of EGP 6,500.00 has been received towards your Credit Card ***8891 on 10/12/2026. Available credit limit is EGP 35,000.00. Thank you.',
      'internal',
      6500.0,
      'real-derived',
    ],
    [
      's25-card-topup-ar',
      'CIB',
      'تم إيداع مبلغ 3,000.00 جم في بطاقتك المنتهية بـ 7740 بتاريخ 10/12/2026 الساعة 11:05. الرصيد المتاح بالبطاقة الآن هو 3,120.00 جم.',
      'internal',
      3000.0,
      'written',
    ],
    [
      's25-card-topup-en',
      'CIB',
      'Top-up Alert: EGP 3,000.00 has been added to your card ending with 7740 on 10/12/2026 11:05. Available card balance is now EGP 3,120.00.',
      'internal',
      3000.0,
      'real-derived',
    ],
    [
      'x01-ar-body-en-sender',
      'CIB',
      'تم خصم 250.00 ج.م من بطاقتك المنتهية بـ 4321 لدى CARREFOUR',
      'spend',
      250.0,
      'written',
    ],
    [
      'x02-en-body-eg-bank',
      'NBE',
      'Your account 1234 was debited EGP 500.00 at CARREFOUR on 12/12/2026',
      'spend',
      500.0,
      'written',
    ],
    [
      'x03-truncated-after-amount',
      'CIB',
      'CIB: تم خصم 199.00 ج.م اشتراك شهري (NETFLIX',
      'spend',
      199.0,
      'written',
    ],
    [
      'x04-truncated-before-amount',
      'CIB',
      'CIB: تم خصم',
      'none',
      null,
      'written',
    ],
    [
      'x05-no-amount-ar',
      'CIB',
      'CIB: تم تحديث بيانات حسابك بنجاح. شكراً لثقتك بنا.',
      'none',
      null,
      'written',
    ],
    [
      'x06-no-amount-en',
      'NBE',
      'Dear customer, your statement is now available in the app.',
      'none',
      null,
      'written',
    ],
  ];

  for (final c in cases) {
    final String id = c[0] as String;
    final String sender = c[1] as String;
    final String body = c[2] as String;
    final String expectKind = c[3] as String;
    final double? expectAmount = c[4] as double?;
    final String provenance = c[5] as String;

    test(id, () {
      // مصدر الرسالة جزء من البيانات: إما مكتوبة هنا، أو مأخوذ شكلها من تليفونه.
      // مفيش «real»: النصوص مش رسايله، واللافتة لازم تقول الحقيقة.
      expect(
        <String>['real-derived', 'written'],
        contains(provenance),
        reason: 'source label for $id',
      );
      final r = EgyptSmsParser.parse(sender, body);
      expect(kindOf(r), expectKind, reason: 'kind for: $body');
      if (expectKind == 'none') {
        expect(r, isNull, reason: 'this message must record nothing: $body');
        return;
      }
      expect(r, isNotNull, reason: 'message was not recognised at all: $body');
      expect(
        r!.amount,
        closeTo(expectAmount!, 0.001),
        reason: 'amount for: $body',
      );
      // The app identifies the bank from the sender, so the sender has to survive parsing.
      expect(
        r.bankCode,
        sender.toUpperCase(),
        reason: 'bank code for sender $sender',
      );
    });
  }
}
