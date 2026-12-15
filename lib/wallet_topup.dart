// شحن المحفظة من بطاقة أو حساب من حساباته.
//
// الرسالة: «تم شحن محفظتك بمبلغ 500.00 جنيه من بطاقة ***7788. رصيدك الحالي في
// فودافون كاش هو 1,499.00 جنيه.»
//
// دي مش مصروف: نفس الفلوس خرجت من حساب ودخلت محفظته. القرار بتاع صاحب التطبيق
// (١٥ ديسمبر): لو الحسابين موجودين عندي، تبقى حركة واحدة بين حسابين — ناقص من
// اللي خرجت منه وزايد في المحفظة، ومش داخلة في المصروف خالص. ولو المحفظة مش
// متسجلة كحساب، تبقى مصروف على الكارت زي ما هي.
//
// الملف ده بيعرف الرسالة ويطلّع الحساب اللي الفلوس خرجت منه. الربط بالقاعدة
// والحسابين في `main.dart` (عشان يحتاج المعاملة والرصيد).
library;

/// الحساب اللي الفلوس خرجت منه في رسالة شحن محفظة.
class WalletTopUp {
  const WalletTopUp({required this.sourceTail});

  /// آخر أرقام الحساب المصدر زي ما الرسالة كتبتها (من غير قناع).
  final String sourceTail;
}

/// بيتعرّف على رسالة شحن محفظة ويرجّع الحساب المصدر، أو null لو مش رسالة شحن.
WalletTopUp? parseWalletTopUp(String text) {
  final String t = text.toLowerCase();
  final bool arabic = RegExp(r'شحن\s+محفظت|شحن\s+المحفظ|تم\s+شحن\s+محفظت')
      .hasMatch(t);
  final bool english = RegExp(
          r'wallet\s+top[-\s]?up|top[-\s]?up\s+to\s+your\s+wallet|added\s+to\s+your\s+wallet')
      .hasMatch(t);
  if (!arabic && !english) return null;

  // المصدر: «من بطاقة ***7788» / «من حسابك 4512» / "from card ... 7788".
  final RegExpMatch? match = RegExp(
    r'(?:من\s+بطاق(?:ة|ه|تك|تكم)?|من\s+حساب(?:ك|كم|ى)?|'
    r'from\s+(?:your\s+)?(?:card|account))'
    r'[^\d]{0,24}?(\d{2,4})(?!\d)',
  ).firstMatch(t);
  if (match == null) return null;
  return WalletTopUp(sourceTail: match.group(1)!);
}
