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
    this.note = '',
  });

  /// The bank's number in the Central Bank of Egypt list.
  final int number;
  final String asset;
  final bool needsLightPlate;
  final String note;
}

const Map<int, BankLogoAsset> kBankLogos = <int, BankLogoAsset>{
  1: BankLogoAsset(number: 1, asset: 'assets/logos/bank-01.png'),
  3: BankLogoAsset(number: 3, asset: 'assets/logos/bank-03.png'),
  5: BankLogoAsset(number: 5, asset: 'assets/logos/bank-05.png'),
  7: BankLogoAsset(number: 7, asset: 'assets/logos/bank-07.png', needsLightPlate: true, note: 'نص كحلي غامق على شفاف — بيختفي على الخلفية الغامقة'),
  8: BankLogoAsset(number: 8, asset: 'assets/logos/bank-08.png', note: 'SVG أبيض بالكامل (fill=#FFFFFF) — لازم خلفية داكنة وراه'),
  11: BankLogoAsset(number: 11, asset: 'assets/logos/bank-11.png'),
  13: BankLogoAsset(number: 13, asset: 'assets/logos/bank-13.png'),
  14: BankLogoAsset(number: 14, asset: 'assets/logos/bank-14.png'),
  19: BankLogoAsset(number: 19, asset: 'assets/logos/bank-19.png'),
  20: BankLogoAsset(number: 20, asset: 'assets/logos/bank-20.png'),
  21: BankLogoAsset(number: 21, asset: 'assets/logos/bank-21.png'),
  22: BankLogoAsset(number: 22, asset: 'assets/logos/bank-22.png'),
  23: BankLogoAsset(number: 23, asset: 'assets/logos/bank-23.png'),
  24: BankLogoAsset(number: 24, asset: 'assets/logos/bank-24.png'),
  25: BankLogoAsset(number: 25, asset: 'assets/logos/bank-25.png'),
  28: BankLogoAsset(number: 28, asset: 'assets/logos/bank-28.png', note: 'favicon ١٦px مكبّر — ضبابي، مش الشعار الكامل'),
  29: BankLogoAsset(number: 29, asset: 'assets/logos/bank-29.png'),
  30: BankLogoAsset(number: 30, asset: 'assets/logos/bank-30.png'),
  31: BankLogoAsset(number: 31, asset: 'assets/logos/bank-31.png'),
  32: BankLogoAsset(number: 32, asset: 'assets/logos/bank-32.png'),
  34: BankLogoAsset(number: 34, asset: 'assets/logos/bank-34.png'),
  35: BankLogoAsset(number: 35, asset: 'assets/logos/bank-35.png'),
  36: BankLogoAsset(number: 36, asset: 'assets/logos/bank-36.png'),
  37: BankLogoAsset(number: 37, asset: 'assets/logos/bank-37.png', needsLightPlate: true, note: 'شعار غامق على شفاف - محتاج خلفية فاتحة'),
};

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
    final double padX = height * 0.22;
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
      padding: EdgeInsets.symmetric(horizontal: height * 0.16, vertical: height * 0.14),
      decoration: BoxDecoration(
        color: logo.needsLightPlate ? const Color(0xFFF7F7F7) : const Color(0xFF16202A),
        borderRadius: BorderRadius.circular(height * 0.24),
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
