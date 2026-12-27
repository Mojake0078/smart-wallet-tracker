// أقسام المحفظة في الرئيسية: زر الإضافة، كاروسيل الكروت، وصفوف الحسابات
// المفتوحة والمقفولة. اتقالت من lib/main.dart في بند ٥٦ مرحلة ٧ بدالة مستقلة
// بباراميترات صريحة بدل ما تقرا حقول الـState. بترجّع List<Widget> زي الأصل
// بالظبط، عشان تتفرش في قايمة الرئيسية من غير أي تغيير في التخطيط.
import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'bank_directory.dart';
import 'bank_logo.dart';
import 'cards_carousel.dart';
import 'design_tokens.dart';
import 'money_format.dart';

List<Widget> buildWalletSections(
  BuildContext context, {
  required List<Map<String, dynamic>> accounts,
  required int currentCardIndex,
  required ValueChanged<int> onCardIndexChanged,
  required VoidCallback onAddAccount,
  required ValueChanged<Map<String, dynamic>> onOpenAccount,
  required ValueChanged<Map<String, dynamic>> onEditAccount,
  required ValueChanged<Map<String, dynamic>> onDeleteAccount,
  required ValueChanged<Map<String, dynamic>> onOpenCardAccount,
}) {
  final openAccounts = accounts.where((a) => a['closed_at'] == null).toList();
  final closedAccounts = accounts
      .where((a) => a['closed_at'] != null)
      .toList();
  final cards = openAccounts
      .where((a) => a['account_type'].toString().contains('card'))
      .toList();
  final otherAccounts = openAccounts
      .where((a) => !a['account_type'].toString().contains('card'))
      .toList();

  return <Widget>[
    // شريط ممتلئ زي المرجع، مش إطار.
    SizedBox(
      height: 46,
      child: ElevatedButton.icon(
        key: const Key('home-add-account'),
        // اللون من الثيم: أخضر الهوية في الفاتح بيبقى #0B7C56 مع نص
        // أبيض (7.05:1)، وفي الغامق والكحلي الثيم بيدي النص الغامق
        // المناسب. الزرار نفسه (الارتفاع والحواف والظل) زي ما هو.
        style: ElevatedButton.styleFrom(
          backgroundColor: Theme.of(context).colorScheme.primary,
          foregroundColor: Theme.of(context).colorScheme.onPrimary,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        onPressed: onAddAccount,
        icon: const Icon(Icons.add_card, size: 20),
        label: const Text(
          'إضافة حساب أو بطاقة بنكية',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
        ),
      ),
    ),
    const SizedBox(height: 20),

    if (cards.isNotEmpty) ...[
      CardsCarousel(
        cards: cards,
        currentIndex: currentCardIndex,
        onIndexChanged: (int i) => onCardIndexChanged(i),
        onDelete: onDeleteAccount,
        onOpenAccount: onOpenCardAccount,
        onEditAccount: (Map<String, dynamic> card) =>
            onEditAccount(card),
      ),
      const SizedBox(height: 18),
    ],

    if (accounts.isEmpty)
      Card(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Padding(
          padding: EdgeInsets.all(16),
          child: Text(
            'اضغط على "+ إضافة حساب أو بطاقة بنكية" بالأعلى لربط بطاقاتك.',
          ),
        ),
      )
    else if (otherAccounts.isEmpty)
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Text(
          'كل حساباتك بطاقات بنكية، ومعروضة فوق.',
          style: TextStyle(
            color: AppColors.secondaryText(context),
            fontSize: 12,
          ),
        ),
      )
    else ...[
      SectionHeader(title: 'الحسابات والمحافظ المرتبطة'),
      const SizedBox(height: 12),
    ],
    // البطاقات معروضة في الكاروسيل فوق، فمينفعش تتكرر هنا؛ القائمة للمحافظ والحسابات بس.
    ...otherAccounts.map((acc) {
      final String name = acc['bank_name'].toString();
      final String display = bankDisplayName(name);
      final String last4 = acc['last4'].toString();
      return GestureDetector(
        key: Key('account-row-${acc['id']}'),
        // الصف كله بيفتح شيت الحساب، و«كشف الحساب» جواه — مش أيقونة تالتة
        // في الصف: على 320dp كانت بتزنق اسم المحفظة، والبند ٦٢ أصلاً
        // طالب الوصول من الضغط على الحساب.
        onTap: () => onOpenAccount(acc),
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              _bankLogoTile(context, name),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // على ٣٢٠ اسم المحفظة كان بيتقص («فودافون ...»)
                    // ونوعها كمان («محفظة إلكترون...»). الاتنين بيصغروا
                    // بدل ما يتقصوا، زي اسم البنك على الكارت.
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        display,
                        maxLines: 1,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    const SizedBox(height: 3),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        '${_accountKindLabel('${acc['account_type']}')} •••• $last4',
                        maxLines: 1,
                        style: TextStyle(
                          color: AppColors.secondaryText(context),
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  MoneyText(
                    formatMoney(acc['balance'] as num),
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        key: Key('account-edit-${acc['id']}'),
                        tooltip: 'تعديل الحساب',
                        padding: EdgeInsets.zero,
                        visualDensity: VisualDensity.compact,
                        constraints: const BoxConstraints.tightFor(
                          width: 30,
                          height: 30,
                        ),
                        icon: Icon(
                          Icons.edit_outlined,
                          size: 18,
                          color: AppColors.secondaryText(context),
                        ),
                        onPressed: () => onEditAccount(acc),
                      ),
                      IconButton(
                        key: Key('account-delete-${acc['id']}'),
                        tooltip: 'حذف الحساب',
                        padding: EdgeInsets.zero,
                        visualDensity: VisualDensity.compact,
                        constraints: const BoxConstraints.tightFor(
                          width: 30,
                          height: 30,
                        ),
                        icon: Icon(
                          Icons.delete_outline,
                          size: 18,
                          color: AppColors.debit(context),
                        ),
                        onPressed: () => onDeleteAccount(acc),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }),

    if (closedAccounts.isNotEmpty) ...[
      const SizedBox(height: 10),
      SectionHeader(title: 'حسابات مقفولة'),
      const SizedBox(height: 4),
      Text(
        'أرقامها اتغيرت، ومعاملاتها القديمة محفوظة عليها.',
        style: TextStyle(
          color: AppColors.secondaryText(context),
          fontSize: 11,
        ),
      ),
      const SizedBox(height: 10),
      ...closedAccounts.map((acc) {
        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: AppColors.secondaryText(context).withOpacity(0.25),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${acc['bank_name']} — ***${acc['last4']}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'مقفول — معاملاته محفوظة',
                      style: TextStyle(
                        color: AppColors.secondaryText(context),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'حذف الحساب ومعاملاته',
                padding: EdgeInsets.zero,
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints.tightFor(
                  width: 32,
                  height: 32,
                ),
                icon: Icon(
                  Icons.delete_outline,
                  size: 20,
                  color: AppColors.debit(context),
                ),
                onPressed: () => onDeleteAccount(acc),
              ),
            ],
          ),
        );
      }),
    ],
  ];
}

Widget _bankLogoTile(
  BuildContext context,
  String bankName, {
  double size = 42,
}) {
  final bool isDark = Theme.of(context).brightness == Brightness.dark;
  final int? number = bankNumberFor(bankName);
  // العلامة العريضة (wideMark في السجل) بتاخد بلاطة بعرض الضعف. البادج كان
  // بيطلب ٢×size من جوه، بس المربع الثابت ٤٢ كان بيقصّه لـ٣٤، فاللوك-أب
  // كان بيترسم صغير (فودافون كاش ٣٤×١٣). والبلاطة بقت بلون العلامة نفسه،
  // فمفيش بلاطة بيضا ورا بلاطة غامقة.
  final bool wide = bankLogoIsWide(number);
  return Container(
    width: wide ? size * 2 : size,
    height: size,
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: bankLogoPlateColor(number, dark: isDark),
      borderRadius: BorderRadius.circular(size * 0.28),
      border: Border.all(
        color: AppColors.secondaryText(context).withOpacity(0.18),
      ),
    ),
    child: BankLogoBadge(
      number: number,
      monogram: bankMonogram(bankName),
      arabicName: bankName,
      size: size - 8,
      dark: isDark,
    ),
  );
}

String _accountKindLabel(String type) {
  switch (type) {
    case 'credit_card':
      return 'بطاقة ائتمان';
    case 'debit_card':
      return 'حساب جاري';
    case 'wallet':
      return 'محفظة إلكترونية';
    default:
      return 'حساب بنكي';
  }
}
