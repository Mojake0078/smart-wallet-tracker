// Bank logos as assets, one per Central Bank of Egypt bank number.
//
// The images come from the banks' own sites and are used here as placeholders
// for identification only. `needsLightPlate` says the mark is dark ink and
// disappears on a dark card, so it is drawn on a white plate; everything else
// is drawn on a dark plate. `note` records what the file actually is, including
// the ones that are not a full logo.
import 'package:flutter/material.dart';

class BankLogoAsset {
  const BankLogoAsset({
    required this.number,
    required this.asset,
    this.needsLightPlate = false,
    this.wideMark = false,
    this.note = '',
  });

  /// The bank's number in the Central Bank of Egypt list.
  final int number;
  final String asset;
  final bool needsLightPlate;

  /// True when the mark is a wide wordmark: in a 36x36 square it would render
  /// under 12px tall and stop being readable, so it gets a plate twice as wide
  /// (72x36). Measured from the file's own pixel size (see manifest.json).
  final bool wideMark;

  final String note;
}

const Map<int, BankLogoAsset> kBankLogos = <int, BankLogoAsset>{
1: BankLogoAsset(number: 1, asset: 'assets/logos/bank-01.png', wideMark: true, needsLightPlate: true, note: 'نص أسود + شعار ذهبي — بيختفي على البلاطة الغامقة'),
  2: BankLogoAsset(number: 2, asset: 'assets/logos/bank-02.png', needsLightPlate: true, wideMark: true),
3: BankLogoAsset(number: 3, asset: 'assets/logos/bank-03.png', wideMark: true),
  4: BankLogoAsset(number: 4, asset: 'assets/logos/bank-04.png', needsLightPlate: true, wideMark: true),
5: BankLogoAsset(number: 5, asset: 'assets/logos/bank-05.png', wideMark: true),
  6: BankLogoAsset(number: 6, asset: 'assets/logos/bank-06.png', needsLightPlate: true, wideMark: true),
7: BankLogoAsset(number: 7, asset: 'assets/logos/bank-07.png', wideMark: true, needsLightPlate: true, note: 'نص كحلي غامق على شفاف — بيختفي على الخلفية الغامقة'),
8: BankLogoAsset(number: 8, asset: 'assets/logos/bank-08.png', wideMark: true, note: 'SVG أبيض بالكامل (fill=#FFFFFF) — لازم خلفية داكنة وراه'),
  10: BankLogoAsset(number: 10, asset: 'assets/logos/bank-10.png', needsLightPlate: true, wideMark: true),
11: BankLogoAsset(number: 11, asset: 'assets/logos/bank-11.png', wideMark: true),
  12: BankLogoAsset(number: 12, asset: 'assets/logos/bank-12.png', needsLightPlate: true, wideMark: true),
13: BankLogoAsset(number: 13, asset: 'assets/logos/bank-13.png'),
14: BankLogoAsset(number: 14, asset: 'assets/logos/bank-14.png', wideMark: true),
  15: BankLogoAsset(number: 15, asset: 'assets/logos/bank-15.png', needsLightPlate: true, wideMark: true),
  16: BankLogoAsset(number: 16, asset: 'assets/logos/bank-16.png', needsLightPlate: true, wideMark: true),
  17: BankLogoAsset(number: 17, asset: 'assets/logos/bank-17.png', needsLightPlate: true, wideMark: true),
  18: BankLogoAsset(number: 18, asset: 'assets/logos/bank-18.png', needsLightPlate: true, wideMark: true),
19: BankLogoAsset(number: 19, asset: 'assets/logos/bank-19.png'),
20: BankLogoAsset(number: 20, asset: 'assets/logos/bank-20.png', wideMark: true),
21: BankLogoAsset(number: 21, asset: 'assets/logos/bank-21.png'),
22: BankLogoAsset(number: 22, asset: 'assets/logos/bank-22.png', wideMark: true),
23: BankLogoAsset(number: 23, asset: 'assets/logos/bank-23.png', needsLightPlate: true),
24: BankLogoAsset(number: 24, asset: 'assets/logos/bank-24.png'),
25: BankLogoAsset(number: 25, asset: 'assets/logos/bank-25.png', wideMark: true, needsLightPlate: true),
  27: BankLogoAsset(number: 27, asset: 'assets/logos/bank-27.png', needsLightPlate: true, wideMark: true),
  28: BankLogoAsset(number: 28, asset: 'assets/logos/bank-28.png', needsLightPlate: true, wideMark: true),
29: BankLogoAsset(number: 29, asset: 'assets/logos/bank-29.png', wideMark: true),
30: BankLogoAsset(number: 30, asset: 'assets/logos/bank-30.png', wideMark: true, needsLightPlate: true),
31: BankLogoAsset(number: 31, asset: 'assets/logos/bank-31.png', wideMark: true),
32: BankLogoAsset(number: 32, asset: 'assets/logos/bank-32.png', wideMark: true),
  33: BankLogoAsset(number: 33, asset: 'assets/logos/bank-33.png', needsLightPlate: true, wideMark: true),
34: BankLogoAsset(number: 34, asset: 'assets/logos/bank-34.png', wideMark: true),
35: BankLogoAsset(number: 35, asset: 'assets/logos/bank-35.png'),
36: BankLogoAsset(number: 36, asset: 'assets/logos/bank-36.png', wideMark: true),
  37: BankLogoAsset(number: 37, asset: 'assets/logos/bank-37.png', needsLightPlate: true, wideMark: true),
  101: BankLogoAsset(number: 101, asset: 'assets/logos/wallet-101.png', wideMark: true, note: 'فودافون كاش — اللوك-أب الرسمي (فودافون | ڤي إف كاش) من ملف Vodafone Egypt: internet.vodafone.com.eg/digital/vf_cash_guide.pdf — جلب ١٢ ديسمبر ٢٠٢٦'),
  102: BankLogoAsset(number: 102, asset: 'assets/logos/wallet-102.png', wideMark: true, note: 'اتصالات كاش — علامة etisalat by e& من موقع اتصالات، أبيض على شفاف'),
  103: BankLogoAsset(number: 103, asset: 'assets/logos/wallet-103.png', note: 'أورنج كاش — علامة أورنج من موقع أورنج'),
  104: BankLogoAsset(number: 104, asset: 'assets/logos/wallet-104.png', wideMark: true, note: 'WE Pay — علامة WE من موقع المصرية للاتصالات، أبيض على شفاف'),
  105: BankLogoAsset(number: 105, asset: 'assets/logos/wallet-105.png', needsLightPlate: true, wideMark: true, note: 'إنستاباي — الأصل من موقع إنستاباي بخلفية بيضاء مش شفافة، والكانفس ٥١٢×٥١٢ اتقص على الكلمة نفسها (٣٢٥×٤٢) فالكلمة بتكبر بدل ما تضيع في فراغ'),
};

/// هل العلامة دي عريضة (wideMark)؟ البلاطة بتتوسّع ليها بدل ما تتقص.
bool bankLogoIsWide(int? number) {
  final BankLogoAsset? logo = number == null ? null : kBankLogos[number];
  return logo != null && logo.asset.trim().isNotEmpty && logo.wideMark;
}

/// لون البلاطة اللي العلامة بتقعد عليها: أبيض للحبر الغامق، غامق للحبر الأبيض،
/// ورمادي للبنك اللي لسه مالوش ملف. البلاطة اللي برّه (صف الحساب) بتستخدم نفس
/// اللون ده، فمينفعش يبقى فيه بلاطتين بلونين ورا بعض.
Color bankLogoPlateColor(int? number, {required bool dark}) {
  final BankLogoAsset? logo = number == null ? null : kBankLogos[number];
  if (logo == null || logo.asset.trim().isEmpty) {
    return dark ? const Color(0xFF263338) : const Color(0xFFF2F4F5);
  }
  return logo.needsLightPlate ? const Color(0xFFF7F7F7) : const Color(0xFF16202A);
}

/// Draws a bank's logo on the plate its colours need, or the fallback letters
/// when we have no logo for that bank yet.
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
            color: fallbackColor, borderRadius: BorderRadius.circular(height * 0.22)),
        child: Text(fallbackLetters,
            style: TextStyle(
                color: Colors.white,
                fontSize: height * 0.42,
                fontWeight: FontWeight.bold)),
      );
    }
    return Container(
      key: Key('logo-plate-$number'),
      width: height * 1.75,
      height: height,
      // نفس مشكلة بلاطة الكارت: نصف القطر (0.24×height) كان أكبر من البادّة
      // (0.16/0.14×height)، فقوس الزاوية كان بياكل الهامش. 0.30 فوق 0.22
      // بيسيب هامش ظاهر على الأربع جهات.
      padding: EdgeInsets.symmetric(horizontal: height * 0.30, vertical: height * 0.30),
      decoration: BoxDecoration(
        color: logo.needsLightPlate ? const Color(0xFFF7F7F7) : const Color(0xFF16202A),
        borderRadius: BorderRadius.circular(height * 0.22),
        border: Border.all(color: Colors.white24, width: height * 0.012),
      ),
      child: Image.asset(
        logo.asset,
        key: Key('logo-$number'),
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
      ),
    );
  }
}


/// The 36x36 square a wallet account row shows. Exactly three states and no
/// fourth: the bank's own logo, a 2-3 letter monogram, or the first Arabic
/// letter of the name. Never an empty square and never a generic bank icon —
/// that is what made every bank look the same.
///
/// A wordmark too wide to read in a square (`BankLogoAsset.wideMark`) gets a
/// plate twice as wide (72x36 at the default size) so the real logo still
/// reads; everything else stays a 36x36 square. The square is never empty and
/// never shows a generic bank icon.
class BankLogoBadge extends StatelessWidget {
  const BankLogoBadge({
    super.key,
    required this.number,
    required this.monogram,
    required this.arabicName,
    this.size = 36,
    this.dark = false,
  });

  /// The bank's number in the Central Bank of Egypt register, when we know it.
  final int? number;

  /// Two or three Latin letters for the monogram state, or '' when the name
  /// carries no Latin at all.
  final String monogram;

  /// The Arabic name the row prints, used for the first-letter state.
  final String arabicName;

  final double size;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final BankLogoAsset? logo = number == null ? null : kBankLogos[number];
    // الحالة الأولى: مفيش لوجو أصلاً في السجل، أو المسار فاضي — منلمسش صورة
    // خالص ونرسم المونوجرام على طول. ده يمنع البلاكة الفاضية والفراغ.
    final bool hasAsset = logo != null && logo.asset.trim().isNotEmpty;
    final bool wide = hasAsset && logo.wideMark;
    final Color plate = bankLogoPlateColor(number, dark: dark);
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
      child: hasAsset ? _logo(logo, plate) : _letters(plate),
    );
  }

  Widget _logo(BankLogoAsset asset, Color plate) {
    // الحالة التانية: الصورة موجودة وبتتحمّل — بنعرض المونوجرام لحد ما أول
    // فريم يجهز، فمفيش لحظة بلاكة بيضا ولا فراغ.
    // الحالة التالتة: الصورة موجودة بس تالفة أو مش بتتحمّل — نفس المونوجرام.
    return Image.asset(
      asset.asset,
      key: Key('logo-$number'),
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
      frameBuilder: (BuildContext context, Widget child, int? frame,
          bool wasSynchronouslyLoaded) {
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
