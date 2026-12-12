// Per-bank card identity: colour, gradient, pattern, logo mark, text colours.
//
// One definition per bank, in one place, so a card is not "one widget with a
// different colour". Nothing in lib/main.dart imports this file; wiring it in is
// the project owner's call.
//
// IMPORTANT, about what this is not: we do not have the banks' real artwork,
// logos or card images. Every definition below is an approximation. `source`
// says where each colour set came from, so when a real asset arrives we know
// exactly which definition to replace:
//   ThemeSource.referenceImage - sampled from a design image the project owner sent
//   ThemeSource.estimate       - my own approximation, no image behind it
//   ThemeSource.userSupplied   - the project owner gave the colours himself
import 'package:flutter/material.dart';
import 'bank_directory.dart';

/// How the card's background is patterned. Drawn in code, not an image asset.
enum CardPattern { diagonalLines, hexGrid, arcs, dots, waves, chevron, none }

/// Where a theme's colours came from.
enum ThemeSource { referenceImage, estimate, userSupplied }

@immutable
class BankCardTheme {
  const BankCardTheme({
    required this.id,
    required this.nameAr,
    required this.nameEn,
    required this.primary,
    required this.secondary,
    required this.pattern,
    required this.logoLetters,
    required this.source,
    required this.sourceNote,
    this.textPrimary = const Color(0xFFFFFFFF),
    this.textSecondary = const Color(0xB3FFFFFF),
  });

  /// Stable key used to look the theme up (account.bankId / card.bankId).
  final String id;
  final String nameAr;
  final String nameEn;

  /// Gradient start (top-left) and end (bottom-right).
  final Color primary;
  final Color secondary;

  final CardPattern pattern;

  /// Letters drawn in the badge. A stand-in mark, never the bank's real logo.
  final String logoLetters;

  final ThemeSource source;

  /// Human sentence naming the exact source of the colours.
  final String sourceNote;

  final Color textPrimary;
  final Color textSecondary;

  /// Gradient for the card face, matching the reference's top-left to
  /// bottom-right direction.
  LinearGradient get gradient => LinearGradient(
        colors: <Color>[primary, secondary],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );

  /// Colour for the row behind the account (same hue, darker).
  Color get rowTint => Color.lerp(secondary, const Color(0xFF000000), 0.45)!;

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'name_ar': nameAr,
        'name_en': nameEn,
        'primary': _hex(primary),
        'secondary': _hex(secondary),
        'pattern': pattern.name,
        'logo_letters': logoLetters,
        'source': source.name,
        'source_note': sourceNote,
      };

  static String _hex(Color c) =>
      '#${(c.value & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
}

/// The definitions. Colours marked referenceImage were sampled from the images
/// the project owner sent; everything else is my approximation and is labelled so.
const Map<String, BankCardTheme> kBankCardThemes = <String, BankCardTheme>{
  'cib': BankCardTheme(
    id: 'cib',
    nameAr: 'البنك التجاري الدولي',
    nameEn: 'CIB',
    primary: Color(0xFF1B518D),
    secondary: Color(0xFF163F75),
    pattern: CardPattern.diagonalLines,
    logoLetters: 'CIB',
    source: ThemeSource.referenceImage,
    sourceNote:
        'الكارت الأول في image-2be625e3.jpg (أزرق، تدرّج شمال-فوق ليمين-تحت)',
  ),
  'nbe': BankCardTheme(
    id: 'nbe',
    nameAr: 'البنك الأهلي المصري',
    nameEn: 'NBE',
    primary: Color(0xFF226047),
    secondary: Color(0xFF1E543E),
    pattern: CardPattern.hexGrid,
    logoLetters: 'NBE',
    source: ThemeSource.referenceImage,
    sourceNote: 'الكارت التاني في image-2be625e3.jpg (أخضر داكن)',
  ),
  'banque_misr': BankCardTheme(
    id: 'banque_misr',
    nameAr: 'بنك مصر',
    nameEn: 'Banque Misr',
    primary: Color(0xFF5A2438),
    secondary: Color(0xFF3E1729),
    pattern: CardPattern.arcs,
    logoLetters: 'BM',
    source: ThemeSource.referenceImage,
    sourceNote: 'لون صف بنك مصر في image-8069e6f2.jpg (نبيتي غامق)',
  ),
  'vodafone_cash': BankCardTheme(
    id: 'vodafone_cash',
    nameAr: 'فودافون كاش',
    nameEn: 'Vodafone Cash',
    primary: Color(0xFFA32A2E),
    secondary: Color(0xFF761518),
    pattern: CardPattern.dots,
    logoLetters: 'VF',
    source: ThemeSource.referenceImage,
    sourceNote: 'لون صف فودافون كاش في image-8069e6f2.jpg (أحمر)',
  ),
  'instapay': BankCardTheme(
    id: 'instapay',
    nameAr: 'إنستا باي',
    nameEn: 'InstaPay',
    primary: Color(0xFF6B2E8F),
    secondary: Color(0xFFE07B39),
    pattern: CardPattern.waves,
    logoLetters: 'IP',
    source: ThemeSource.referenceImage,
    sourceNote: 'لون صف إنستا باي في image-8069e6f2.jpg (بنفسجي إلى برتقالي)',
  ),
  'qnb': BankCardTheme(
    id: 'qnb',
    nameAr: 'بنك قطر الوطني الأهلي',
    nameEn: 'QNB',
    primary: Color(0xFF4B2E63),
    secondary: Color(0xFF2B1A3A),
    pattern: CardPattern.chevron,
    logoLetters: 'QNB',
    source: ThemeSource.estimate,
    sourceNote: 'تقدير مني: مفيش صورة لكارت QNB عندنا',
  ),
  'alex_bank': BankCardTheme(
    id: 'alex_bank',
    nameAr: 'بنك الإسكندرية',
    nameEn: 'Alex Bank',
    primary: Color(0xFF7A3B12),
    secondary: Color(0xFF4E2509),
    pattern: CardPattern.diagonalLines,
    logoLetters: 'AB',
    source: ThemeSource.estimate,
    sourceNote: 'تقدير مني: مفيش صورة لكارت بنك الإسكندرية عندنا',
  ),
};

/// Used for any bank without its own definition: a neutral grey card, clearly
/// marked as a fallback in the source note.
const BankCardTheme kFallbackCardTheme = BankCardTheme(
  id: 'unknown',
  nameAr: 'بنك غير معروف',
  nameEn: 'Bank',
  primary: Color(0xFF3A4348),
  secondary: Color(0xFF232B2F),
  pattern: CardPattern.none,
  logoLetters: '--',
  source: ThemeSource.estimate,
  sourceNote: 'لون محايد مؤقت لحد ما يبقى للبنك تعريف',
);

BankCardTheme cardThemeFor(String bankId) =>
    kBankCardThemes[bankId] ?? kFallbackCardTheme;

/// How many themes came from a real image vs from my own estimate. Printed by
/// the design test so the split is visible in every run.
Map<String, int> cardThemeSourceCount() {
  final Map<String, int> out = <String, int>{};
  for (final BankCardTheme t in kBankCardThemes.values) {
    out[t.source.name] = (out[t.source.name] ?? 0) + 1;
  }
  return out;
}

/// Which register number has a designed card of its own.
///
/// This is the whole of what is card-specific: the register in
/// bank_directory.dart decides what a name means, and this says which of those
/// identities has artwork. A bank on the register without an entry here keeps
/// the neutral fallback rather than borrowing another bank's colours.
const Map<int, String> kThemeIdByBankNumber = <int, String>{
  1: 'banque_misr',
  2: 'nbe',
  8: 'alex_bank',
  10: 'cib',
  16: 'qnb',
};

/// The card theme id for free text, or '' when nothing recognises it.
///
/// `bankEntryFor` resolves the name, including the wallets, so there is no
/// second name table here. A bank answers from [kThemeIdByBankNumber]; anything
/// else asks the register's own wallet map through `nonBankIdentityFor`.
String bankThemeIdFor(String raw) {
  final BankEntry? entry = bankEntryFor(raw);
  if (entry == null) return '';
  return kThemeIdByBankNumber[entry.number] ?? nonBankIdentityFor(raw);
}
