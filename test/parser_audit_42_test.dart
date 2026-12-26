import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart';

/// The 21 message types he approved, Arabic and English, run against [EgyptSmsParser].
///
/// Every case states what the app must do with it. A failure here is the parser, not the
/// test: the expected values come from the message, not from what the code happens to do.
/// The bodies are the same ones in the 13 December audit; the two marked REAL are copied
/// from his own phone.
void main() {
  String kindOf(ParsedSmsResult? r) {
    if (r == null) return 'none';
    if (r.isInternal) return 'internal';
    return r.type == 'credit' ? 'income' : 'spend';
  }

  final cases = <List<Object?>>[
    [
      'T01-transfer-debit-ar',
      'NBE',
      'بنك مصر: تم تحويل مبلغ 1,000.00 ج.م من حسابك 1234 إلى 01012345678 بتاريخ 12/12/2026. رصيدك المتاح 4,500.00 ج.م',
      'spend',
      1000.0,
      null,
      null,
    ],
    [
      'T01-transfer-debit-en',
      'CIB',
      'CIB: A transfer of EGP 1,000.00 from your account 1234 to 01012345678 was completed on 12/12/2026. Available balance EGP 4,500.00',
      'spend',
      1000.0,
      null,
      null,
    ],
    [
      'T02-transfer-credit-ar',
      'NBE',
      'تم استلام تحويل بمبلغ 2,000.00 ج.م من AHMED SAMIR إلى حسابك 1234. رصيدك الحالي 6,500.00 ج.م',
      'income',
      2000.0,
      null,
      null,
    ],
    [
      'T02-transfer-credit-en',
      'NBE',
      'Your account 1234 has been credited with EGP 2,000.00 from AHMED SAMIR. Available balance EGP 6,500.00',
      'income',
      2000.0,
      null,
      6500.0,
    ],
    [
      'T03-instapay-ar',
      'INSTAPAY',
      'InstaPay: تم تحويل 750.00 ج.م من حسابك إلى AHMED عبر إنستاباي. رقم المرجع 123456789',
      'spend',
      750.0,
      'AHMED',
      null,
    ],
    [
      'T03-instapay-en',
      'INSTAPAY',
      'InstaPay: EGP 750.00 transferred from your account ending 1234 to AHMED. Ref 123456789',
      'spend',
      750.0,
      null,
      null,
    ],
    [
      'T04-transfer-fee-ar',
      'NBE',
      'بنك مصر: تم تحويل 500.00 ج.م برسوم 5.00 ج.م. إجمالي 505.00 ج.م من حسابك 1234. رصيدك 3,000.00 ج.م',
      'spend',
      500.0,
      null,
      null,
    ],
    [
      'T04-transfer-fee-en',
      'CIB',
      'Transfer of EGP 500.00 plus fee EGP 5.00 (total EGP 505.00) from your account 1234',
      'spend',
      500.0,
      null,
      null,
    ],
    [
      'T05-gov-transfer-fee-ar',
      'BM',
      'بنك مصر: تحويل لمحافظة القاهرة بمبلغ 300.00 ج.م برسوم 10.00 ج.م من حسابك 1234',
      'spend',
      300.0,
      null,
      null,
    ],
    [
      'T05-gov-transfer-fee-en',
      'BM',
      'Banque Misr: Governorate transfer of EGP 300.00 plus fees EGP 10.00 from your account 1234',
      'spend',
      300.0,
      null,
      null,
    ],
    [
      'T06-wallet-credit-ar',
      'VODAFONE',
      'فودافون كاش: تم استلام 200.00 ج.م من 01012345678. رصيدك الحالي 350.00 ج.م',
      'income',
      200.0,
      null,
      null,
    ],
    [
      'T06-wallet-credit-en',
      'VODAFONE',
      'Vodafone Cash: You have received EGP 200.00 from 01012345678. Current balance EGP 350.00',
      'income',
      200.0,
      null,
      350.0,
    ],
    [
      'T07-wallet-balance-ar',
      'VODAFONE',
      'فودافون كاش: رصيدك الحالي 125.50 ج.م',
      'none',
      null,
      null,
      null,
    ],
    [
      'T07-wallet-balance-en',
      'VODAFONE',
      'Vodafone Cash: Your current balance is EGP 125.50',
      'none',
      null,
      null,
      null,
    ],
    [
      'T08-store-purchase-ar',
      'BM',
      'بنك مصر: عملية شراء بمبلغ 89.50 ج.م من بطاقتك *1234 لدى TALABAT. الرصيد 1,200 ج.م',
      'spend',
      89.5,
      'TALABAT',
      null,
    ],
    [
      'T08-store-purchase-en',
      'CIB',
      'Purchase of EGP 250.00 on card ending 1234 at CARREFOUR',
      'spend',
      250.0,
      'CARREFOUR',
      null,
    ],
    [
      'T09-online-purchase-ar',
      'CIB',
      'CIB: تم خصم 300.00 EGP في AMAZON EG. رصيدك 900 EGP',
      'spend',
      300.0,
      'AMAZON EG',
      null,
    ],
    [
      'T09-online-purchase-en',
      'CIB',
      'CIB: Your credit card ending 5678 was charged EGP 1,249.99 at AMAZON EG on 06-DEC',
      'spend',
      1249.99,
      'AMAZON EG',
      null,
    ],
    [
      'T10-atm-ar',
      'BM',
      'بنك مصر: تم سحب مبلغ 2000 جنيه من ماكينة ATM بتاريخ 01/11/2025 رقم العملية 123456',
      'spend',
      2000.0,
      null,
      null,
    ],
    [
      'T10-atm-en',
      'NBE',
      'NBE: ATM withdrawal of EGP 2,000.00 from account ending 4421. Balance: EGP 3,200.50',
      'spend',
      2000.0,
      null,
      null,
    ],
    [
      'T11-cash-deposit-ar',
      'NBE',
      'تم إيداع مبلغ 5,000.00 ج.م نقداً في حسابك 1234. رصيدك الحالي 9,500.00 ج.م',
      'income',
      5000.0,
      null,
      9500.0,
    ],
    [
      'T11-cash-deposit-en',
      'NBE',
      'Cash deposit of EGP 5,000.00 to your account 1234 has been completed. Available balance EGP 9,500.00',
      'income',
      5000.0,
      null,
      9500.0,
    ],
    [
      'T12-subscription-ar',
      'CIB',
      'CIB: تم خصم 199.00 ج.م اشتراك شهري (NETFLIX) من بطاقتك المنتهية بـ 4321',
      'spend',
      199.0,
      'NETFLIX',
      null,
    ],
    [
      'T12-subscription-en',
      'CIB',
      'Your card ending 4321 was debited EGP 199.00 for your NETFLIX subscription',
      'spend',
      199.0,
      'NETFLIX',
      null,
    ],
    [
      'T13-bills-ar',
      'FAWRY',
      'Fawry: تم دفع 200 جنيه فاتورة كهرباء',
      'spend',
      200.0,
      null,
      null,
    ],
    [
      'T13-bills-en',
      'CIB',
      'Payment of EGP 450.00 to VODAFONE was successful using card ending 1234. Available balance EGP 1,100.00',
      'spend',
      450.0,
      null,
      1100.0,
    ],
    [
      'T14-refund-ar-real',
      'CIB',
      'تم رد مبلغ 2,867.92 جم إلى بطاقتك المنتهية بـ 8891 من التاجر SEIF PHARMACY بتاريخ 06/12/2026. الرصيد المتاح بالبطاقة هو 29,073.32 جم.',
      'income',
      2867.92,
      'SEIF PHARMACY',
      29073.32,
    ],
    [
      'T14-refund-en',
      'CIB',
      'Refund of EGP 120.00 to your card ending 4321 from CARREFOUR has been processed. Available balance EGP 1,300.00',
      'income',
      120.0,
      null,
      1300.0,
    ],
    [
      'T15-declined-transfer-ar',
      'NBE',
      'بنك مصر: تم رفض تحويل بمبلغ 1,000.00 ج.م من حسابك 1234 لعدم كفاية الرصيد',
      'none',
      null,
      null,
      null,
    ],
    [
      'T15-declined-transfer-en',
      'NBE',
      'Your transfer of EGP 1,000.00 from account 1234 was declined due to insufficient funds. Available balance EGP 250.00',
      'none',
      null,
      null,
      null,
    ],
    [
      'T16-declined-purchase-ar',
      'CIB',
      'CIB: تم رفض عملية شراء بمبلغ 450.00 ج.م على بطاقتك المنتهية بـ 4321 لدى CARREFOUR',
      'none',
      null,
      null,
      null,
    ],
    [
      'T16-declined-purchase-en',
      'CIB',
      'Your purchase of EGP 450.00 at CARREFOUR on card ending 4321 was declined',
      'none',
      null,
      null,
      null,
    ],
    [
      'T17-salary-ar',
      'NBE',
      'تم إيداع راتب شهر ديسمبر بمبلغ 15,000.00 ج.م في حسابك',
      'income',
      15000.0,
      null,
      null,
    ],
    [
      'T17-salary-en',
      'NBE',
      'Your account 1234 has been credited with EGP 15,000.00 salary. Available balance EGP 18,000.00',
      'income',
      15000.0,
      null,
      18000.0,
    ],
    [
      'T18-bank-fees-ar',
      'BM',
      'بنك مصر: تم خصم رسوم إدارة الحساب 25.00 ج.م من حسابك 1234',
      'spend',
      25.0,
      null,
      null,
    ],
    [
      'T18-bank-fees-en',
      'BM',
      'Bank charges of EGP 25.00 have been debited from your account 1234',
      'spend',
      25.0,
      null,
      null,
    ],
    [
      'T19-internal-ar',
      'CIB',
      'تحويل بين حساباتك: تم تحويل 1,000 جنيه',
      'internal',
      1000.0,
      null,
      null,
    ],
    [
      'T19-internal-en',
      'CIB',
      'Transfer of EGP 300.00 to your account completed',
      'internal',
      300.0,
      null,
      null,
    ],
    [
      'T20-mobile-topup-ar',
      'VODAFONE',
      'فودافون كاش: تم شحن رصيد 50.00 ج.م لرقم 01012345678',
      'spend',
      50.0,
      null,
      null,
    ],
    [
      'T20-mobile-topup-en',
      'VODAFONE',
      'Top-up of EGP 50.00 to 01012345678 was successful',
      'spend',
      50.0,
      null,
      null,
    ],
    [
      'T21-reversal-ar',
      'CIB',
      'تم عكس عملية بمبلغ 250.00 ج.م على بطاقتك المنتهية بـ 4321. رصيدك الحالي 3,500.00 ج.م',
      'income',
      250.0,
      null,
      3500.0,
    ],
    [
      'T21-reversal-en',
      'CIB',
      'Reversal: EGP 250.00 has been reversed to your card ending 4321. Available balance EGP 3,500.00',
      'income',
      250.0,
      null,
      3500.0,
    ],
  ];

  for (final c in cases) {
    final String id = c[0] as String;
    final String sender = c[1] as String;
    final String body = c[2] as String;
    final String expectKind = c[3] as String;
    final double? expectAmount = c[4] as double?;
    final String? expectMerchant = c[5] as String?;
    final double? expectBalance = c[6] as double?;

    test(id, () {
      final r = EgyptSmsParser.parse(sender, body);
      expect(kindOf(r), expectKind, reason: 'kind for: $body');
      if (expectAmount != null) {
        expect(
          r,
          isNotNull,
          reason: 'message was not recognised at all: $body',
        );
        expect(
          r!.amount,
          closeTo(expectAmount, 0.001),
          reason: 'amount for: $body',
        );
      }
      if (expectMerchant != null) {
        expect(r!.merchant, expectMerchant, reason: 'merchant for: $body');
      }
      if (expectBalance != null) {
        expect(
          r!.newBalance,
          closeTo(expectBalance, 0.001),
          reason: 'balance for: $body',
        );
      }
    });
  }
}
