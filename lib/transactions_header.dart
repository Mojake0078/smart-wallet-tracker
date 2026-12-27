// هيدر قسم المعاملات في الرئيسية: العنوان وأزرار «الكل» والتصفية. اتقال من
// lib/main.dart في بند ٥٦ مرحلة ٧ كودجت مستقلة بباراميترات صريحة.
import 'package:flutter/material.dart';

import 'app_icons.dart';

class TransactionsHeader extends StatelessWidget {
  const TransactionsHeader({
    super.key,
    required this.filterActive,
    required this.filterSummary,
    required this.onOpenAll,
    required this.onOpenFilter,
    required this.onClearFilter,
  });

  /// التصفية شغالة ولا لأ — بيغيّر شكل الزرار (لون + علامة المسح).
  final bool filterActive;

  /// ملخّص التصفية اللي بيتعرض في التلميح وعلى الزرار.
  final String filterSummary;

  final VoidCallback onOpenAll;
  final VoidCallback onOpenFilter;
  final VoidCallback onClearFilter;

  @override
  Widget build(BuildContext context) {
  final bool active = filterActive;
  final Color accent = Theme.of(context).colorScheme.primary;
  // العنوان في سطر لوحده، والأزرار في سطر تحته: «الكل» جنب زرار التصفية.
  // قبل كده كانوا في سطر واحد، واسم حساب طويل في زرار التصفية كان بيزق
  // العنوان فينزل سطرين. كده العنوان بيفضل سطر واحد مهما طال اسم الحساب.
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      const Text(
        'أحدث المعاملات التلقائية',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
      ),
      const SizedBox(height: 6),
      Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: <Widget>[
          // «الكل» بيفتح شاشة كل العمليات. القسم ده بيفضل معاينة آخر
          // الحركات، والشاشة الكاملة هي اللي فيها البحث والفلاتر والتجميع.
          InkWell(
            key: const Key('tx-open-all'),
            borderRadius: BorderRadius.circular(24),
            onTap: onOpenAll,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      'الكل',
                      style: TextStyle(
                        fontSize: 12,
                        color: accent,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(width: 2),
                    Icon(AppIcons.caretLeft, size: 12, color: accent),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Tooltip(
              message: active ? filterSummary : 'تصفية وفرز',
              child: Container(
                decoration: BoxDecoration(
                  color: active ? accent.withOpacity(0.16) : null,
                  border: Border.all(color: accent.withOpacity(0.5)),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    InkWell(
                      key: const Key('tx-filter-button'),
                      borderRadius: BorderRadius.circular(24),
                      onTap: onOpenFilter,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: Padding(
                          padding: EdgeInsetsDirectional.only(
                            start: 12,
                            end: active ? 4 : 12,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              if (!active) ...<Widget>[
                                Icon(Icons.tune, size: 16, color: accent),
                                const SizedBox(width: 6),
                              ],
                              ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 120,
                                ),
                                child: Text(
                                  active ? filterSummary : 'تصفية',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: accent,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (active)
                      InkWell(
                        key: const Key('tx-filter-clear'),
                        borderRadius: BorderRadius.circular(24),
                        onTap: onClearFilter,
                        child: SizedBox(
                          width: 48,
                          height: 48,
                          child: Icon(Icons.close, size: 18, color: accent),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    ],
  );
  }
}
