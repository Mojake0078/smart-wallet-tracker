// جهات التقسيط والشراء الآجل (BNPL) في مصر — سجل مستقل عن سجل البنوك.
//
// جهة التقسيط مش بنك، والبنك مش جهة تقسيط: كل مجموعة لها مجلد أصول خاص بها
// (`assets/instalments/` مقابل `assets/logos/`)، ومحدش بيتطابق مع التاني.
//
// الاسم العربي هو اللي بيتخزن في الخطة (provider_name)، واللاتيني للعرض
// اللاتيني. `domain` هو اللي بيسّمّي ملف العلامة:
//   assets/instalments/<domain>-mark.png
// العلامة واحدة لكل الجهات، على بلاطة بيضا واحدة في الثيمين — زي منتقي الجهات.
// الجهة اللي مالهاش علامة موثقة (`domain == ''`) بتاخد بلاطة فاضية بعلامة
// الاستفهام مش موجودة: بنعرض الاسم في بلاطة فاضية، ومفيش مونوجرام مخترع.
import 'package:flutter/material.dart';

class InstalmentProvider {
  const InstalmentProvider({
    required this.nameAr,
    required this.nameEn,
    this.domain = '',
    this.aliases = const <String>[],
  });

  final String nameAr;
  final String nameEn;

  /// دومين الجهة، أو '' لما لسه مفيش علامة موثقة.
  final String domain;

  /// أسماء بديلة بتتكتب في الخطة أو بتتقال في الكلام.
  final List<String> aliases;

  String get displayName => nameAr;

  bool get hasMark => domain.isNotEmpty;

  /// ملف العلامة الوحيد. بلاطة واحدة بيضا في الثيمين، فالملف واحد.
  String get mark => 'assets/instalments/$domain-mark.png';
}

/// السجل. اللي متحقّق من موقعه الرسمي بس هو اللي له `domain`.
///
/// المتأسس من التسعة اللي تصميم الأقساط سمّاها: فاليو، حالًا، سهولة، Sympl،
/// Contact، فرصة، خزنة، Lucky، Tabby. اللي لسه من غير علامة موثقة (فرصة،
/// Lucky) موجود بالاسم وبيفتح خطة عادي — بس من غير علامة.
const List<InstalmentProvider> kInstalmentProviders = <InstalmentProvider>[
  InstalmentProvider(
    nameAr: 'فاليو',
    nameEn: 'valU',
    domain: 'valu.com.eg',
    aliases: <String>['valU', 'فاليو', 'Value'],
  ),
  InstalmentProvider(
    nameAr: 'حالًا',
    nameEn: 'Halan',
    domain: 'halan.com',
    aliases: <String>['Halan', 'حالًا', 'حالا'],
  ),
  InstalmentProvider(
    nameAr: 'سهولة',
    nameEn: 'Souhoola',
    domain: 'souhoola.com',
    aliases: <String>['Souhoola', 'سهولة', 'Souhoola Egypt'],
  ),
  InstalmentProvider(
    nameAr: 'سيمبل',
    nameEn: 'Sympl',
    domain: 'sympl.ai',
    aliases: <String>['Sympl', 'سيمبل', 'sympl'],
  ),
  InstalmentProvider(
    nameAr: 'كونتكت',
    nameEn: 'Contact',
    domain: 'contact.eg',
    aliases: <String>['Contact', 'كونتكت', 'Contact Now'],
  ),
  InstalmentProvider(
    nameAr: 'خزنة',
    nameEn: 'Khazna',
    domain: 'khazna.app',
    aliases: <String>['Khazna', 'خزنة'],
  ),
  InstalmentProvider(
    nameAr: 'تابي',
    nameEn: 'Tabby',
    domain: 'tabby.ai',
    aliases: <String>['Tabby', 'تابي'],
  ),
  // فرصة: العلامة متقصوصة من الشبكة المرجعية نفسها (مفيش مصدر أعلى دقة).
  InstalmentProvider(
    nameAr: 'فرصة',
    nameEn: 'Forsa',
    domain: 'forsaegypt.com',
    aliases: <String>['Forsa', 'فرصة'],
  ),
  // Lucky: علامة من موقعها الرسمي thelucky.app.
  InstalmentProvider(
    nameAr: 'Lucky',
    nameEn: 'Lucky',
    domain: 'thelucky.app',
    aliases: <String>['Lucky', 'لاكي'],
  ),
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

/// بلاطة علامة الجهة — بلاطة بيضا واحدة، في الثيمين، لكل الجهات.
///
/// القاعدة اللي المستخدم طلبها: مفيش بلاطة غامقة لبعض الجهات وبيضا لبعض، ومفيش
/// جهة من غير بلاطة. اللي مالهاش علامة موثقة بتاخد نفس البلاطة فاضية، والاسم
/// اللي تحتها هو اللي بيعرّفها.
class InstalmentMark extends StatelessWidget {
  const InstalmentMark({
    super.key,
    required this.provider,
    this.size = 44,
    this.selected = false,
  });

  final InstalmentProvider provider;
  final double size;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFFFF),
        borderRadius: BorderRadius.circular(size * 0.28),
        border: Border.all(
          color: selected
              ? InstalmentMarkTokens.accent
              : (dark ? const Color(0x24FFFFFF) : const Color(0x1F000000)),
          width: selected ? 2 : 1,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: dark ? const Color(0x40000000) : const Color(0x0F000000),
            blurRadius: size * 0.16,
            offset: Offset(0, size * 0.04),
          ),
        ],
      ),
      child: provider.hasMark
          ? Image.asset(
              provider.mark,
              key: Key('inst-mark-${provider.domain}'),
              fit: BoxFit.contain,
              filterQuality: FilterQuality.high,
              errorBuilder: (BuildContext c, Object e, StackTrace? s) =>
                  const SizedBox.shrink(),
            )
          : const SizedBox.shrink(),
    );
  }
}

/// لون التحديد في بلاطة الجهة.
class InstalmentMarkTokens {
  InstalmentMarkTokens._();
  static const Color accent = Color(0xFF10B981);
}
