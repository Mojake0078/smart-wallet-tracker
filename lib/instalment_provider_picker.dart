// منتقي جهات التقسيط: شبكة بعلامات، زي منتقي أورا، بدل ليستة أسماء.
//
// الشكل: مربع علامة + اسم تحته، تلاتة في الصف. الجهة اللي مالهاش علامة موثقة
// بتظهر بالاسم بس في نفس المقاس (المربع بيتحجز فاضي)، فالgrid ما بيتلخبطش.
import 'package:flutter/material.dart';

import 'instalment_providers.dart';

class InstProviderPicker extends StatelessWidget {
  const InstProviderPicker({
    super.key,
    required this.providers,
    required this.selected,
    required this.onPick,
    this.columns = 3,
    this.markSize = 52,
  });

  /// جهات إضافية بتيجي من بيانات المستخدم (أسماء خطط موجودة) — بتتعرض فوق.
  final List<InstalmentProvider> providers;
  final String? selected;
  final ValueChanged<InstalmentProvider> onPick;
  final int columns;
  final double markSize;

  @override
  Widget build(BuildContext context) {
    final List<InstalmentProvider> all = <InstalmentProvider>[
      ...providers,
      ...kInstalmentProviders
          .where((InstalmentProvider p) => !providers.any((InstalmentProvider q) =>
              q.nameAr == p.nameAr || q.nameEn == p.nameEn)),
    ];
    return GridView.builder(
      key: const Key('inst-provider-grid'),
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: columns,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        // الارتفاع محسوب من مقاس المربع + سطر الاسم، مش نسبة: النسبة كانت
        // بتقص 19px على 390 عرض فيطلع overflow.
        mainAxisExtent: markSize + 34,
      ),
      itemCount: all.length,
      itemBuilder: (BuildContext context, int i) {
        final InstalmentProvider p = all[i];
        final bool isSelected = selected == p.nameAr || selected == p.nameEn;
        return InkWell(
          key: Key('inst-provider-${p.nameEn}'),
          borderRadius: BorderRadius.circular(16),
          onTap: () => onPick(p),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              InstalmentMark(
                provider: p,
                size: markSize,
                dark: Theme.of(context).brightness == Brightness.dark,
              ),
              const SizedBox(height: 6),
              Text(
                p.displayName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
