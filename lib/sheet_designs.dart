// تلات اتجاهات تصميم مختلفة لورقة تفاصيل المعاملة — للعرض بس، مش موصّلة
// بالتطبيق. الوظائف نفسها في التلاتة (النوع، الحساب، اسم المتجر، التصنيف)،
// اللي بيتغيّر هو العرض.
//
// كل واحدة مبنية من نفس مكوّنات التطبيق الحقيقية: نفس `formatMoney`، نفس
// `AppColors`، نفس أيقونات `kCategories`، ونفس بطاقة المعاملة في الاتجاه C.
import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_icons.dart';
import 'bank_card_theme.dart';
import 'categories.dart';
import 'message_text.dart';
import 'money_format.dart';
import 'transaction_card.dart';

@immutable
class SheetDesignData {
  const SheetDesignData({
    required this.amount,
    required this.merchant,
    required this.bankName,
    required this.last4,
    required this.categoryId,
    required this.type,
    required this.dateText,
    required this.timeText,
    required this.rawText,
  });

  final double amount;
  final String merchant;
  final String bankName;
  final String last4;
  final String categoryId;

  /// 'debit' أو 'credit' أو 'transfer'.
  final String type;
  final String dateText;
  final String timeText;
  final String rawText;

  AppCategory get category => categoryById(categoryId);

  String get typeLabel => switch (type) {
    'credit' => 'دخل',
    'transfer' => 'تحويل',
    _ => 'مصروف',
  };

  String get amountText => formatMoney(amount, withCurrency: false);
}

const SheetDesignData kSampleSheetData = SheetDesignData(
  amount: 1240.50,
  merchant: 'CARREFOUR EGYPT',
  bankName: 'البنك التجاري الدولي',
  last4: '6520',
  categoryId: 'food',
  type: 'debit',
  dateText: '10/12/2026',
  timeText: '18:20',
  rawText: 'Your Credit Card ending with 6520 was used for EGP 1,240.50 at CARREFOUR EGYPT on 10-DEC-2026 18:20. Available credit limit is EGP 48,759.50.',
);

/// A — قريب من ORA: ورقة فاتحة وهوا، المبلغ والتاجر في المقدمة، التحكم شرائح
/// صغيرة، والتصنيف حبّة ملوّنة.
class SheetDesignA extends StatelessWidget {
  const SheetDesignA({super.key, this.data = kSampleSheetData});

  final SheetDesignData data;

  @override
  Widget build(BuildContext context) {
    const Color ink = Color(0xFF111827);
    const Color muted = Color(0xFF6B7280);
    final AppCategory cat = data.category;
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFFFFFFFF),
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFFE5E7EB),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: <Widget>[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFF3F4F6),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text(
                  'CIB',
                  style: TextStyle(
                    color: ink,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '•••• ${data.last4}',
                textDirection: TextDirection.ltr,
                style: const TextStyle(color: muted, fontSize: 12),
              ),
              const Spacer(),
              Text(
                '${data.dateText} · ${data.timeText}',
                textDirection: TextDirection.ltr,
                style: const TextStyle(color: muted, fontSize: 11),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            data.merchant,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: ink,
              fontSize: 17,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            data.amountText,
            textDirection: TextDirection.ltr,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: ink,
              fontSize: 36,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            data.typeLabel,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: data.type == 'debit'
                  ? const Color(0xFFB91C1C)
                  : (data.type == 'credit' ? const Color(0xFF0B7C56) : muted),
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 22),
          // التحكم: شرائح صغيرة، صف واحد.
          Row(
            children: <Widget>[
              for (final List<String> t in <List<String>>[
                <String>['debit', 'مصروف'],
                <String>['credit', 'دخل'],
                <String>['transfer', 'تحويل'],
              ])
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: data.type == t[0] ? ink : const Color(0xFFF3F4F6),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      t[1],
                      style: TextStyle(
                        color: data.type == t[0] ? Colors.white : muted,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          // التصنيف حبّة ملوّنة + الحساب جنبها.
          Row(
            children: <Widget>[
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: cat.color.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(cat.icon, size: 15, color: cat.color),
                    const SizedBox(width: 6),
                    Text(
                      cat.nameAr,
                      style: TextStyle(
                        color: cat.color,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFF3F4F6),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${data.bankName} • ${data.last4}',
                  style: const TextStyle(color: muted, fontSize: 12),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          // اسم المتجر: سطر فاتح بخط سفلي، زي نماذج ORA.
          Text('اسم المتجر', style: TextStyle(color: muted, fontSize: 11)),
          const SizedBox(height: 4),
          Text(
            data.merchant,
            style: const TextStyle(
              color: ink,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Container(height: 1, color: const Color(0xFFE5E7EB)),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF9FAFB),
              borderRadius: BorderRadius.circular(12),
            ),
            child: MessageBodyText(
              data.rawText,
              style: const TextStyle(
                color: Color(0xFF4B5563),
                fontSize: 10,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// B — نموذج مجمّع: أقسام بفواصل، والتحكم صفوف والقيمة على الطرف.
class SheetDesignB extends StatelessWidget {
  const SheetDesignB({super.key, this.data = kSampleSheetData});

  final SheetDesignData data;

  Widget _row(
    BuildContext context,
    String label,
    String value, {
    IconData? icon,
    Color? iconColor,
    bool chevron = true,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Icon(icon, size: 18, color: iconColor),
            const SizedBox(width: 10),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              color: AppColors.secondaryText(context),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ),
          if (chevron) ...<Widget>[
            const SizedBox(width: 6),
            Icon(
              AppIcons.caretLeft,
              size: 16,
              color: AppColors.secondaryText(context),
            ),
          ],
        ],
      ),
    );
  }

  Widget _sectionTitle(BuildContext context, String title) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 18, 16, 6),
    child: Text(
      title,
      style: TextStyle(
        fontSize: 11,
        letterSpacing: 0.4,
        color: AppColors.secondaryText(context),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final AppCategory cat = data.category;
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Row(
              children: <Widget>[
                Text(
                  'تفاصيل المعاملة',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Spacer(),
                Icon(
                  Icons.close,
                  size: 18,
                  color: AppColors.secondaryText(context),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Text(
                  data.amountText,
                  textDirection: TextDirection.ltr,
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(width: 8),
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    data.typeLabel,
                    style: TextStyle(
                      fontSize: 12,
                      color: data.type == 'debit'
                          ? AppColors.debit(context)
                          : AppColors.credit(context),
                    ),
                  ),
                ),
              ],
            ),
          ),
          _sectionTitle(context, 'التفاصيل'),
          Container(
            color: Theme.of(context).scaffoldBackgroundColor,
            child: Column(
              children: <Widget>[
                _row(
                  context,
                  'النوع',
                  data.typeLabel,
                  icon: Icons.swap_vert,
                  chevron: false,
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),
                _row(
                  context,
                  'الحساب',
                  '${data.bankName} • ${data.last4}',
                  icon: Icons.account_balance,
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),
                _row(
                  context,
                  'التصنيف',
                  cat.nameAr,
                  icon: cat.icon,
                  iconColor: cat.color,
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),
                _row(
                  context,
                  'اسم المتجر',
                  data.merchant,
                  icon: Icons.storefront,
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),
                _row(
                  context,
                  'التاريخ',
                  '${data.dateText} · ${data.timeText}',
                  icon: Icons.schedule,
                  chevron: false,
                ),
              ],
            ),
          ),
          _sectionTitle(context, 'الرسالة الأصلية'),
          Container(
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Theme.of(context).scaffoldBackgroundColor,
              borderRadius: BorderRadius.circular(12),
            ),
            child: MessageBodyText(
              data.rawText,
              style: TextStyle(
                fontSize: 10,
                height: 1.4,
                color: AppColors.secondaryText(context),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// C — البطاقة أولاً: بطاقة البنك نفسها جوّه الورقة، والتحكم تحتها.
class SheetDesignC extends StatelessWidget {
  const SheetDesignC({super.key, this.data = kSampleSheetData});

  final SheetDesignData data;

  @override
  Widget build(BuildContext context) {
    final AppCategory cat = data.category;
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.secondaryText(context).withOpacity(0.4),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 14),
          TransactionCard(
            width: MediaQuery.sizeOf(context).width - 32,
            data: TransactionCardData(
              bankTheme: cardThemeFor('cib'),
              amount: data.amount,
              direction: data.type == 'credit'
                  ? TxDirection.income
                  : (data.type == 'transfer'
                        ? TxDirection.transfer
                        : TxDirection.expense),
              merchant: data.merchant,
              dateText: data.dateText,
              timeText: data.timeText,
              last4: data.last4,
              rawText: data.rawText,
            ),
          ),
          const SizedBox(height: 14),
          // تحكم واحد مجمّع في كبسولة، والحساب والتصنيف صفّين تحتها.
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: Theme.of(context).scaffoldBackgroundColor,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              children: <Widget>[
                for (final List<String> t in <List<String>>[
                  <String>['debit', 'مصروف'],
                  <String>['credit', 'دخل'],
                  <String>['transfer', 'تحويل'],
                ])
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      decoration: BoxDecoration(
                        color: data.type == t[0]
                            ? const Color(0xFF10B981)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        t[1],
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: data.type == t[0]
                              ? Colors.white
                              : AppColors.secondaryText(context),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: Theme.of(context).scaffoldBackgroundColor,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: <Widget>[
                Icon(
                  Icons.account_balance,
                  size: 18,
                  color: AppColors.secondaryText(context),
                ),
                const SizedBox(width: 10),
                const Text('الحساب', style: TextStyle(fontSize: 12)),
                const Spacer(),
                Text(
                  '${data.bankName} • ${data.last4}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  AppIcons.caretLeft,
                  size: 16,
                  color: AppColors.secondaryText(context),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: Theme.of(context).scaffoldBackgroundColor,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: <Widget>[
                Icon(cat.icon, size: 18, color: cat.color),
                const SizedBox(width: 10),
                const Text('التصنيف', style: TextStyle(fontSize: 12)),
                const Spacer(),
                Text(
                  cat.nameAr,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  AppIcons.caretLeft,
                  size: 16,
                  color: AppColors.secondaryText(context),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: Theme.of(context).scaffoldBackgroundColor,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: <Widget>[
                Icon(
                  Icons.storefront,
                  size: 18,
                  color: AppColors.secondaryText(context),
                ),
                const SizedBox(width: 10),
                const Text('اسم المتجر', style: TextStyle(fontSize: 12)),
                const Spacer(),
                Text(
                  data.merchant,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(Icons.edit, size: 14, color: Color(0xFF10B981)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
