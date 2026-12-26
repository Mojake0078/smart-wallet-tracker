// لوجوهات البنوك والمحافظ كأصول، واحدة لكل رقم على سجل البنك المركزي.
//
// كل علامة متسمّاة بدومين البنك (`cibeg.com`)، مش برقم (`bank-10`)، زي ما
// اللي بيحصل: الرقم بيتغيّر مع أي ترتيب للسجل، والدومين ثابت. ولكل علامة
// **نسختين** من نفس العلامة الرسمية:
//   `<الدومين>-on-light.png`  للبلاطة الفاتحة
//   `<الدومين>-on-dark.png`   للبلاطة الغامقة — موجودة بس لو البراند نفسه
//                             عنده نسخة بيضا رسمية أو العلامة أحادية اللون.
//
// مفيش تلوين مخترع: لون البراند ما بيتغيّرش عشان يبان. العلامة اللي ملهاش
// نسخة بيضا بتقعد على بلاطة فاتحة في الثيمين (`lightPlate`)، وده أرحم من
// علامة بلون غلط. الصور كلها شفافة من غير بلاطة مطبوخة جواها.
//
// الصور من مواقع البنوك نفسها؛ المصدر والتاريخ والقياسات في
// `assets/logos/logo_manifest.json` و`tool/logo_sources.json`.
import 'package:flutter/material.dart';

class BankLogoAsset {
  const BankLogoAsset({
    required this.number,
    required this.domain,
    this.wideMark = false,
    this.lightPlate = false,
    this.darkPlate = false,
    this.note = '',
  });

  /// رقم البنك في سجل البنك المركزي.
  final int number;

  /// دومين البنك — ده اللي بيسّمّي الملفين.
  final String domain;

  /// العلامة عريضة: في مربع 36×36 هتترسم أقل من 12px طول، فبتاخد بلاطة
  /// بعرض الضعف (72×36). مقاسة من نسبة عرض الملف لطوله.
  final bool wideMark;

  /// مفيش نسخة بيضا رسمية للعلامة، فبتقعد على بلاطة فاتحة في الثيمين.
  final bool lightPlate;

  /// العلامة حبر أبيض على شفاف (فودافون كاش، اتصالات): بتقرا على الغامق
  /// وبتهرب على الفاتح، فبتقعد على بلاطة غامقة في الثيمين.
  final bool darkPlate;

  final String note;

  String get assetLight => 'assets/logos/$domain-on-light.png';
  String get assetDark => 'assets/logos/$domain-on-dark.png';

  /// الملف اللي بيتعرض فعلاً على البلاطة دي.
  String assetFor({required bool dark}) {
    if (darkPlate) return assetDark;
    if (lightPlate) return assetLight;
    return dark ? assetDark : assetLight;
  }
}

const Map<int, BankLogoAsset> kBankLogos = <int, BankLogoAsset>{
  1: BankLogoAsset(
    number: 1,
    domain: 'banquemisr.com',
    wideMark: true,
    lightPlate: true,
  ),
  2: BankLogoAsset(
    number: 2,
    domain: 'nbe.com.eg',
    lightPlate: true,
    note: 'رمز البنك المربع من mini-logo.svg الرسمي على موقعهم (فيكتور) بدل القفل اللي كان بيدوب',
  ),
  3: BankLogoAsset(
    number: 3,
    domain: 'ealb.com',
    wideMark: true,
    darkPlate: true,
    note: 'حبر العلامة فاتح (ختم دهبي + نص رمادي) فبيقرا على بلاطة غامقة؛ موقع البنك نفسه واقف على صفحة parking فمفيش نسخة أحسن موثقة',
  ),
  4: BankLogoAsset(
    number: 4,
    domain: 'abe.gov.eg',
    wideMark: true,
    lightPlate: true,
  ),
  5: BankLogoAsset(
    number: 5,
    domain: 'idb.com.eg',
    wideMark: true,
    lightPlate: true,
  ),
  6: BankLogoAsset(
    number: 6,
    domain: 'bdc.com.eg',
    wideMark: true,
    darkPlate: true,
    note: 'شعار هيدر موقعهم نسخة حبر أبيض — على بلاطة غامقة في الثيمين',
  ),
  7: BankLogoAsset(
    number: 7,
    domain: 'theubeg.com',
    wideMark: true,
    lightPlate: true,
    note: 'نص كحلي غامق على شفاف — بيختفي على الخلفية الغامقة',
  ),
  8: BankLogoAsset(
    number: 8,
    domain: 'alexbank.com',
    wideMark: true,
    note: 'النسخة الرسمية الكاملة: الخضراء (بالقوس البرتقالي وسطر Intesa) على الفاتح، والبيضا على الغامق',
  ),
  9: BankLogoAsset(
    number: 9,
    domain: 'midbank.com.eg',
    wideMark: true,
    note: 'النسختين الرسميتين من هيدر موقع البنك',
  ),
  10: BankLogoAsset(
    number: 10,
    domain: 'cibeg.com',
    wideMark: true,
    lightPlate: true,
  ),
  11: BankLogoAsset(
    number: 11,
    domain: 'attijariwafabank.com.eg',
    wideMark: true,
    lightPlate: true,
  ),
  12: BankLogoAsset(
    number: 12,
    domain: 'saib.com.eg',
    wideMark: true,
    lightPlate: true,
  ),
  13: BankLogoAsset(
    number: 13,
    domain: 'credit-agricole.com.eg',
    lightPlate: true,
  ),
  14: BankLogoAsset(number: 14, domain: 'emiratesnbd.com.eg', wideMark: true),
  15: BankLogoAsset(
    number: 15,
    domain: 'scbank.com.eg',
    wideMark: true,
    lightPlate: true,
  ),
  16: BankLogoAsset(
    number: 16,
    domain: 'qnb.com.eg',
    wideMark: true,
    lightPlate: true,
  ),
  17: BankLogoAsset(
    number: 17,
    domain: 'banknxt.com',
    wideMark: true,
    lightPlate: true,
  ),
  18: BankLogoAsset(
    number: 18,
    domain: 'abkegypt.com',
    wideMark: true,
    darkPlate: true,
    note: 'أزرق على أبيض هو الشكل الرسمي؛ على بلاطة غامقة عشان الأزرق الفاتح يبان',
  ),
  19: BankLogoAsset(number: 19, domain: 'fabmisr.com', darkPlate: true),
  20: BankLogoAsset(
    number: 20,
    domain: 'kfh.com.eg',
    wideMark: true,
    darkPlate: true,
  ),
  21: BankLogoAsset(
    number: 21,
    domain: 'faisalbank.com.eg',
    darkPlate: true,
    note: 'العلامة دهبي فاتح (حبر ~0.60) وكانت على بلاطة فاتحة فمش باينة — نفس العلامة على بلاطة غامقة في الثيمين',
  ),
  22: BankLogoAsset(
    number: 22,
    domain: 'hdb-egy.com',
    darkPlate: true,
    note: 'مكعّب البنك مقصوص من ملفهم الرسمي 1920px — القفل العريض كان مش مقروء في حجم الصف',
  ),
  23: BankLogoAsset(number: 23, domain: 'albaraka.com.eg', darkPlate: true),
  24: BankLogoAsset(number: 24, domain: 'nbk.com.eg', lightPlate: true),
  25: BankLogoAsset(
    number: 25,
    domain: 'adib.eg',
    wideMark: true,
    lightPlate: true,
  ),
  26: BankLogoAsset(
    number: 26,
    domain: 'adcb.com.eg',
    lightPlate: true,
    note: 'رمز البنك فقط (نجمة ADCB) من موقعه الرسمي — الموقع بيحط الاسم كنص جنبها',
  ),
  27: BankLogoAsset(
    number: 27,
    domain: 'egbank.com',
    wideMark: true,
    lightPlate: true,
  ),
  28: BankLogoAsset(
    number: 28,
    domain: 'aaib.com',
    wideMark: true,
    lightPlate: true,
  ),
  29: BankLogoAsset(
    number: 29,
    domain: 'hsbc.com.eg',
    wideMark: true,
    lightPlate: true,
  ),
  30: BankLogoAsset(
    number: 30,
    domain: 'bank-abc.com',
    wideMark: true,
    lightPlate: true,
  ),
  31: BankLogoAsset(
    number: 31,
    domain: 'edbe.com.eg',
    wideMark: true,
    darkPlate: true,
  ),
  32: BankLogoAsset(
    number: 32,
    domain: 'aibegypt.com',
    wideMark: true,
    darkPlate: true,
  ),
  33: BankLogoAsset(number: 33, domain: 'citi.com', lightPlate: true),
  34: BankLogoAsset(
    number: 34,
    domain: 'arabbank.com',
    wideMark: true,
    lightPlate: true,
  ),
  35: BankLogoAsset(number: 35, domain: 'mashreq.com', darkPlate: true),
  36: BankLogoAsset(
    number: 36,
    domain: 'sc.com',
    wideMark: true,
    lightPlate: true,
  ),
  37: BankLogoAsset(
    number: 37,
    domain: 'onebank.eg',
    wideMark: true,
    lightPlate: true,
  ),
  // 101: الملف الجديد مربع ١٦٠×١٦٠ بخلفية بيضا من جواه (مش حبر أبيض على شفاف
  // زي القديم)، فـwideMark متسجّلة وبلاطة الغامق اتشالت. لو الملف اتغيّر،
  // راجع الاتنين: عرض البلاطة وحبر العلامة.
  101: BankLogoAsset(
    number: 101,
    domain: 'vodafone.com.eg',
    wideMark: true,
    note: 'علامة فودافون الحمرا (الدائرة بالكومة البيضا) — النسخة البيضا القديمة كانت بتختفي على الفاتح',
  ),
  102: BankLogoAsset(
    number: 102,
    domain: 'etisalat.eg',
    wideMark: true,
    darkPlate: true,
  ),
  103: BankLogoAsset(
    number: 103,
    domain: 'orange.eg',
    wideMark: true,
    darkPlate: true,
  ),
  104: BankLogoAsset(
    number: 104,
    domain: 'te.eg',
    wideMark: true,
    lightPlate: true,
    note: 'شعار WE البنفسجي من te.eg؛ النسخة القديمة كانت حبر أبيض بتاع الفوتر',
  ),
  105: BankLogoAsset(
    number: 105,
    domain: 'instapay.eg',
    wideMark: true,
    lightPlate: true,
  ),
  108: BankLogoAsset(
    number: 108,
    domain: 'fawry.com',
    wideMark: true,
    lightPlate: true,
  ),
};

/// هل العلامة دي عريضة؟ البلاطة بتتوسّع ليها بدل ما تتقص.
bool bankLogoIsWide(int? number) {
  final BankLogoAsset? logo = number == null ? null : kBankLogos[number];
  return logo != null && logo.wideMark;
}

/// لون البلاطة اللي العلامة بتقعد عليها.
///
/// البلاطة بقت من الثيم (فاتحة على الفاتح، غامقة على الغامق)، ما عدا العلامة
/// اللي ملهاش نسخة بيضا: دي بتقعد على بلاطة فاتحة في الثيمين عشان تفضل
/// بلونها الصح. البنك اللي لسه مالوش ملف بياخد رمادي خفيف.
Color bankLogoPlateColor(int? number, {required bool dark}) {
  final BankLogoAsset? logo = number == null ? null : kBankLogos[number];
  if (logo == null) {
    return dark ? const Color(0xFF263338) : const Color(0xFFF2F4F5);
  }
  if (logo.lightPlate) return const Color(0xFFF7F7F7);
  if (logo.darkPlate) return const Color(0xFF16202A);
  return dark ? const Color(0xFF16202A) : const Color(0xFFFFFFFF);
}

/// البلاطة اللي الصورة بتقعد عليها في `BankLogo`.
Color _plateFor(BankLogoAsset logo, bool dark) =>
    bankLogoPlateColor(logo.number, dark: dark);

bool _isDark(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark;

/// يرسم علامة البنك على البلاطة اللي ألوانها محتاجاها، أو الحروف البديلة
/// لما البنك لسه مالوش لوجو.
class BankLogo extends StatelessWidget {
  const BankLogo({
    super.key,
    required this.number,
    required this.height,
    this.fallbackLetters = '--',
    this.fallbackColor = const Color(0xFF1D282C),
  });

  final int number;
  final double height;
  final String fallbackLetters;
  final Color fallbackColor;

  @override
  Widget build(BuildContext context) {
    final BankLogoAsset? logo = kBankLogos[number];
    if (logo == null) {
      return Container(
        height: height,
        width: height * 1.45,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: fallbackColor,
          borderRadius: BorderRadius.circular(height * 0.22),
        ),
        child: Text(
          fallbackLetters,
          style: TextStyle(
            color: Colors.white,
            fontSize: height * 0.42,
            fontWeight: FontWeight.bold,
          ),
        ),
      );
    }
    final bool dark = _isDark(context);
    return Container(
      key: Key('logo-plate-$number'),
      width: height * 1.75,
      height: height,
      padding: EdgeInsets.symmetric(
        horizontal: height * 0.30,
        vertical: height * 0.30,
      ),
      decoration: BoxDecoration(
        color: _plateFor(logo, dark),
        borderRadius: BorderRadius.circular(height * 0.22),
        border: Border.all(color: Colors.white24, width: height * 0.012),
      ),
      child: Image.asset(
        logo.assetFor(dark: dark),
        key: Key('logo-$number'),
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
      ),
    );
  }
}

/// المربع اللي صف الحساب بيعرضه. تلات حالات ومالهمش رابعة: علامة البنك،
/// مونوجرام ٢–٣ حروف، أو أول حرف عربي من الاسم. مفيش مربع فاضي أبداً.
class BankLogoBadge extends StatelessWidget {
  const BankLogoBadge({
    super.key,
    required this.number,
    required this.monogram,
    required this.arabicName,
    this.size = 36,
    this.dark,
  });

  /// رقم البنك في سجل البنك المركزي، لما نعرفه.
  final int? number;

  /// حروف المونوجرام، أو '' لما الاسم ملهوش لاتيني خالص.
  final String monogram;

  /// الاسم العربي اللي الصف بيطبعه، بيستخدم لأول حرف.
  final String arabicName;

  final double size;

  /// الثيم اللي البلاطة بتتلوّن بيه. null = من الـcontext.
  final bool? dark;

  @override
  Widget build(BuildContext context) {
    final bool isDark = dark ?? _isDark(context);
    final BankLogoAsset? logo = number == null ? null : kBankLogos[number];
    final bool hasAsset = logo != null;
    final bool wide = hasAsset && logo.wideMark;
    final Color plate = bankLogoPlateColor(number, dark: isDark);
    return Container(
      key: const Key('account-logo-square'),
      width: wide ? size * 2 : size,
      height: size,
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: plate,
        borderRadius: BorderRadius.circular(10),
      ),
      child: hasAsset ? _logo(logo, plate, isDark) : _letters(plate),
    );
  }

  Widget _logo(BankLogoAsset asset, Color plate, bool dark) {
    return Image.asset(
      asset.assetFor(dark: dark),
      key: Key('logo-$number'),
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
      frameBuilder:
          (
            BuildContext context,
            Widget child,
            int? frame,
            bool wasSynchronouslyLoaded,
          ) {
            if (wasSynchronouslyLoaded || frame != null) return child;
            return _letters(plate);
          },
      errorBuilder: (BuildContext context, Object error, StackTrace? stack) =>
          _letters(plate),
    );
  }

  Widget _letters(Color plate) {
    final String text = monogram.isNotEmpty ? monogram : _firstArabic();
    final bool lightPlate = plate.computeLuminance() > 0.5;
    return Text(
      text,
      key: const Key('account-logo-letters'),
      textAlign: TextAlign.center,
      maxLines: 1,
      style: TextStyle(
        color: lightPlate ? const Color(0xFF16202A) : Colors.white,
        fontSize: text.length <= 1 ? size * 0.46 : size * 0.33,
        fontWeight: FontWeight.bold,
        letterSpacing: 0.5,
      ),
    );
  }

  String _firstArabic() {
    for (final int unit in arabicName.trim().runes) {
      final String ch = String.fromCharCode(unit);
      if (RegExp(r'[\u0600-\u06FF]').hasMatch(ch)) return ch;
    }
    return '؟';
  }
}
