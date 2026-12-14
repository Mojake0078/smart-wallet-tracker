// جهات التقسيط والشراء الآجل (BNPL) في مصر — سجل مستقل عن سجل البنوك.
//
// جهة التقسيط مش بنك، والبنك مش جهة تقسيط: كل مجموعة لها مجلد أصول خاص بها
// (`assets/instalments/` مقابل `assets/logos/`)، ومحدش بيتطابق مع التاني.
//
// الاسم العربي هو اللي بيتخزن في الخطة (provider_name)، واللاتيني للعرض
// اللاتيني. `domain` هو اللي بيسّمّي ملفي العلامة:
//   assets/instalments/<domain>-on-light.png
//   assets/instalments/<domain>-on-dark.png
// والجهة اللي مالهاش علامة موثقة (`domain == ''`) بتتعرض بالاسم بس — مفيش
// مونوجرام ومفيش علامة مخترعة.
import 'package:flutter/material.dart';

class InstalmentProvider {
  const InstalmentProvider({
    required this.nameAr,
    required this.nameEn,
    this.domain = '',
    this.darkMark = false,
    this.aliases = const <String>[],
  });

  final String nameAr;
  final String nameEn;

  /// دومين الجهة، أو '' لما لسه مفيش علامة موثقة.
  final String domain;

  /// فيه نسخة بيضا رسمية من العلامة (بتقعد على بلاطة غامقة).
  final bool darkMark;

  /// أسماء بديلة بتتكتب في الخطة أو بتتقال في الكلام.
  final List<String> aliases;

  String get displayName => nameAr;

  bool get hasMark => domain.isNotEmpty;

  String get markLight => 'assets/instalments/$domain-on-light.png';
  String get markDark => 'assets/instalments/$domain-on-dark.png';

  String markFor({required bool dark}) =>
      dark && darkMark ? markDark : markLight;
}

/// السجل. اللي متحقّق من موقعه الرسمي بس هو اللي له `domain`.
///
/// المتأسس من التسعة اللي تصميم الأقساط سمّاها: فاليو، حالًا، سهولة، Sympl،
/// Contact، فرصة، خزنة، Lucky، Tabby. اللي لسه من غير علامة موثقة (فرصة،
/// Lucky) موجود بالاسم وبيفتح خطة عادي — بس من غير علامة.
const List<InstalmentProvider> kInstalmentProviders = <InstalmentProvider>[
  InstalmentProvider(
      nameAr: 'فاليو', darkMark: true, nameEn: 'valU', domain: 'valu.com.eg',
      aliases: <String>['valU', 'فاليو', 'Value']),
  InstalmentProvider(
      nameAr: 'حالًا', nameEn: 'Halan', domain: 'halan.com',
      aliases: <String>['Halan', 'حالًا', 'حالا']),
  InstalmentProvider(
      nameAr: 'سهولة', darkMark: true, nameEn: 'Souhoola', domain: 'souhoola.com',
      aliases: <String>['Souhoola', 'سهولة', 'Souhoola Egypt']),
  InstalmentProvider(
      nameAr: 'سيمبل', nameEn: 'Sympl', domain: 'sympl.ai',
      aliases: <String>['Sympl', 'سيمبل', 'sympl']),
  InstalmentProvider(
      nameAr: 'كونتكت', nameEn: 'Contact', domain: 'contact.eg',
      aliases: <String>['Contact', 'كونتكت', 'Contact Now']),
  InstalmentProvider(
      nameAr: 'خزنة', nameEn: 'Khazna', domain: 'khazna.app',
      aliases: <String>['Khazna', 'خزنة']),
  InstalmentProvider(
      nameAr: 'تابي', darkMark: true, nameEn: 'Tabby', domain: 'tabby.ai',
      aliases: <String>['Tabby', 'تابي']),
  // من غير علامة موثقة لحد دلوقتي: موقعهم مش موصول من بيئة الشغل.
  InstalmentProvider(
      nameAr: 'فرصة', nameEn: 'Forsa', aliases: <String>['Forsa', 'فرصة']),
  InstalmentProvider(
      nameAr: 'Lucky', nameEn: 'Lucky', aliases: <String>['Lucky', 'لاكي']),
];

/// الجهة اللي الاسم ده بيشاور عليها، أو null لو الاسم مش في السجل.
InstalmentProvider? instalmentProviderFor(String raw) {
  final String name = raw.trim();
  if (name.isEmpty) return null;
  for (final InstalmentProvider p in kInstalmentProviders) {
    if (p.nameAr == name || p.nameEn == name) return p;
    if (p.aliases.any((String a) => a == name)) return p;
  }
  // مطابقة جزئية: الخطة بتتخزن أحيانًا «فاليو — أجهزة منزلية».
  for (final InstalmentProvider p in kInstalmentProviders) {
    for (final String candidate in <String>[p.nameAr, p.nameEn, ...p.aliases]) {
      if (candidate.length >= 4 && name.contains(candidate)) return p;
    }
  }
  return null;
}

/// مربع علامة الجهة، بنفس منطق مربع البنك: علامة موثقة أو لا شيء.
///
/// الجهة اللي مالهاش علامة مش بتاخد مربع فاضي — المكان بيتحجز بعرض المربع
/// عشان الصف ما يتحركش، والاسم لوحده هو اللي بيبان.
class InstalmentMark extends StatelessWidget {
  const InstalmentMark({
    super.key,
    required this.provider,
    this.size = 44,
    this.dark,
  });

  final InstalmentProvider provider;
  final double size;
  final bool? dark;

  @override
  Widget build(BuildContext context) {
    if (!provider.hasMark) return SizedBox(width: size, height: size);
    final bool isDark = dark ?? Theme.of(context).brightness == Brightness.dark;
    // بلاطة العلامة بتتبع الثيم لو فيه نسخة بيضا رسمية؛ غير كده بلاطة فاتحة
    // في الثيمين عشان العلامة تفضل بلونها الصح — نفس قاعدة البنوك.
    final bool lightTile = !isDark || !provider.darkMark;
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: lightTile ? const Color(0xFFFFFFFF) : const Color(0xFF1B262B),
        borderRadius: BorderRadius.circular(size * 0.28),
        border: Border.all(
            color: lightTile ? const Color(0x1A000000) : const Color(0x33FFFFFF)),
      ),
      child: Image.asset(
        provider.markFor(dark: isDark),
        key: Key('inst-mark-${provider.domain}'),
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
        errorBuilder: (BuildContext c, Object e, StackTrace? s) =>
            const SizedBox.shrink(),
      ),
    );
  }
}
