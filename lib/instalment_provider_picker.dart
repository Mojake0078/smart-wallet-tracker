// منتقي جهات التقسيط بشكل شبكي: أربعة في الصف، كل بلاطة زي التانية.
//
// القاعدة واحدة لكل جهة: مربع أبيض بنفس المقاس ونفس الحواف ونفس الظل في
// الوضعين (فاتح وغامق)، العلامة في النص، والاسم تحتها. مفيش بلاطة غامقة لجهة
// وبيضا لجهة، ومفيش جهة من غير بلاطة.
import 'package:flutter/material.dart';

import 'instalment_providers.dart';

class InstProviderPicker extends StatelessWidget {
  const InstProviderPicker({
    super.key,
    required this.providers,
    required this.selected,
    required this.onPick,
    this.columns = 4,
    this.tileSize = 66,
  });

  /// جهات إضافية بتيجي من بيانات المستخدم (أسماء خطط موجودة) — بتتعرض الأول.
  final List<InstalmentProvider> providers;
  final String? selected;
  final ValueChanged<InstalmentProvider> onPick;
  final int columns;
  final double tileSize;

  @override
  Widget build(BuildContext context) {
    final List<InstalmentProvider> all = <InstalmentProvider>[
      ...providers,
      ...kInstalmentProviders.where((InstalmentProvider p) => !providers.any(
          (InstalmentProvider q) => q.nameAr == p.nameAr || q.nameEn == p.nameEn)),
    ];
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color labelColor =
        dark ? const Color(0xFFF3F6F6) : const Color(0xFF0F172A);
    return GridView.builder(
      key: const Key('inst-provider-grid'),
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: columns,
        mainAxisSpacing: 12,
        crossAxisSpacing: 6,
        // الارتفاع من مقاس البلاطة + سطر الاسم، مش نسبة — النسبة كانت بتقص
        // على ٣٩٠ عرض.
        mainAxisExtent: tileSize + 26,
      ),
      itemCount: all.length,
      itemBuilder: (BuildContext context, int i) {
        final InstalmentProvider p = all[i];
        final bool isSelected = selected == p.nameAr || selected == p.nameEn;
        return InkWell(
          key: Key('inst-provider-${p.nameEn}'),
          borderRadius: BorderRadius.circular(tileSize * 0.28),
          onTap: () => onPick(p),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              InstalmentMark(
                provider: p,
                size: tileSize,
                selected: isSelected,
              ),
              const SizedBox(height: 7),
              Text(
                p.displayName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11,
                  height: 1.1,
                  fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                  color: labelColor,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
