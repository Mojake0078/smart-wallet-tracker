/// Synthetic test identities. A suffix belongs to its sender, not to a
/// separate rotating list. The shared bank fixtures use the same identities
/// as the small bank/wallet simulation where it names an account.
const benchmarkAccountSuffixes = <String, String>{
  'NBE': '4512',
  'CIB': '6520',
  'BM': '3091',
  'QNB': '3321',
  'InstaPay': '4512',
  'VF-Cash': '5678',
};

const benchmarkMessageCount = 1000;

({String sender, String body}) benchmarkSmsAt(int index) {
  const merchants = [
    'CARREFOUR EGYPT',
    'TALABAT EGYPT',
    'AMAZON.EG',
    'VODAFONE EGYPT',
    'UBER EGYPT',
    'ZARA EGYPT',
  ];
  if (index % 15 == 0) {
    return (
      sender: 'NBE',
      body:
          'رمز التحقق الخاص بك هو ${100000 + index} لإتمام عملية بمبلغ 500.00 جم. لا تشارك الرمز مع أحد.',
    );
  }
  if (index % 20 == 0) {
    return (
      sender: 'CIB',
      body:
          'Declined: Transaction of EGP 1,500.00 on card ***${benchmarkAccountSuffixes['CIB']} at IKEA EGYPT on 10/12/2026 was declined.',
    );
  }
  if (index % 5 == 0) {
    final amount = (1000 + (index % 40) * 100).toStringAsFixed(2);
    return (
      sender: 'NBE',
      body:
          'تم إضافة مبلغ $amount جم إلى حسابك رقم ***${benchmarkAccountSuffixes['NBE']} بتاريخ 10/12/2026 (تحويل راتب) [دفعة اختبار رقم $index].',
    );
  }
  final sender = benchmarkAccountSuffixes.keys.elementAt(
    index % merchants.length,
  );
  final suffix = benchmarkAccountSuffixes[sender]!;
  final merchant = merchants[index % merchants.length];
  final amount = (120 + (index % 25) * 35.5).toStringAsFixed(2);
  return (
    sender: sender,
    body:
        'تم خصم مبلغ $amount جم من بطاقتك ***$suffix لدى $merchant بتاريخ 10/12/2026 [رسالة اختبار رقم $index].',
  );
}
