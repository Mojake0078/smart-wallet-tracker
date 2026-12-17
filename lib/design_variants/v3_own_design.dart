// النسخة ٣: تصميمي أنا — مش تقليد ORA ومش هوية محمد الحالية.
//
// الفكرة اللي بنيت عليها: تطبيق فلوس بيقول الحقيقة. فالشاشة الرئيسية مش
// كارت كبير بتدرّج؛ هي ورقة فيها رقم واحد كبير (اللي فاضل لحد آخر الشهر)،
// وتحته الحساب مكتوب بالكلام (دخل ناقص مصروف)، وشريط أيام بيوريك فين
// إنت من الشهر. مفيش رقم متوقّع ولا ميزانية مخترعة.
//
// القواعد اللي التزمت بيها: مفيش زاوية حادة، مفيش بني، مفيش زرار عايم،
// الأرقام 123، والمبالغ كلها من `formatMoney`.
//
// الفعل الأساسي (إضافة) مش في شريط سفلي مرتفع: هو جنب الحاجة اللي بيضيفها
// — «+ إضافة» على الحسابات، و«الكل» على الدفتر.
import 'package:flutter/material.dart';

import '../app_colors.dart';
import '../app_icons.dart';
import '../bank_card_theme.dart';
import '../money_format.dart';
import 'variant_data.dart';
import 'variant_kit.dart';

class Variant3Home extends StatelessWidget {
  const Variant3Home({super.key, required this.data, required this.dark});

  final VariantData data;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final VariantPalette p = dark ? kV3Dark : kV3Light;
    return Theme(
      data: variantTheme(p),
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          backgroundColor: p.background,
          body: SafeArea(
            bottom: false,
            child: Column(
              children: <Widget>[
                _topBar(p),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.only(bottom: 20),
                    children: <Widget>[
                      _monthTicks(p),
                      const SizedBox(height: 16),
                      _headline(p),
                      const SizedBox(height: 14),
                      _twoToneBar(p, data),
                      const SizedBox(height: 16),
                      _statRow(p),
                      const SizedBox(height: 20),
                      _section(p, 'حساباتك', '+ إضافة'),
                      _accounts(p),
                      const SizedBox(height: 20),
                      _section(p, 'دفتر الحركة', 'الكل'),
                      _ledger(context, p),
                    ],
                  ),
                ),
              ],
            ),
          ),
          bottomNavigationBar: _FlatBar(palette: p, selected: 0),
        ),
      ),
    );
  }

  Widget _topBar(VariantPalette p) {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(18, 10, 18, 2),
      child: Row(
        children: <Widget>[
          Text(
            '${arabicMonthName(data.now)} ${data.now.year}',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: p.inkSoft,
            ),
          ),
          const Spacer(),
          Icon(AppIcons.gearSix, size: 19, color: p.inkSoft),
        ],
      ),
    );
  }

  /// شريط أيام الشهر: اليوم اللي عدّى بلون، واللي جاي خط فاتح. بيقول «فين
  /// إنت من الشهر» من غير رقم متوقّع.
  Widget _monthTicks(VariantPalette p) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: SizedBox(
        height: 26,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: <Widget>[
            for (int day = 1; day <= data.daysInMonth; day++)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 1.5),
                  child: Container(
                    height: day == data.now.day
                        ? 24
                        : (day < data.now.day ? 15 : 8),
                    decoration: BoxDecoration(
                      color: day == data.now.day
                          ? p.ink
                          : (day < data.now.day
                              ? p.primary.withOpacity(0.62)
                              : p.line),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _headline(VariantPalette p) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'المتاح لحد آخر الشهر',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: p.inkSoft,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              MoneyText(
                moneyNoCurrency(data.remaining),
                textDirection: TextDirection.ltr,
                style: TextStyle(
                  fontSize: 42,
                  height: 1,
                  fontWeight: FontWeight.w700,
                  color: p.ink,
                ),
              ),
              const SizedBox(width: 6),
              Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Text(
                  kMoneySuffix,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: p.inkSoft,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          // الحساب مكتوب بالكلام: مفيش رقم جاي من غير ما تشوف منين.
          Text(
            'دخل الشهر ${moneyNoCurrency(data.monthIncome, decimals: false)} '
            'ناقص اللي اتصرف '
            '${moneyNoCurrency(data.monthSpend, decimals: false)}. '
            'باقي ${data.daysLeft} يوم، يعني '
            '${moneyNoCurrency(data.dailyAllowance, decimals: false)} في اليوم.',
            style: TextStyle(fontSize: 11.5, height: 1.6, color: p.inkSoft),
          ),
        ],
      ),
    );
  }

  Widget _statRow(VariantPalette p) {
    final List<({String label, String value})> cells =
        <({String label, String value})>[
      (
        label: 'صرفت النهاردة',
        value: moneyNoCurrency(data.todaySpend, decimals: false),
      ),
      (label: 'باقي يوم', value: '${data.daysLeft}'),
      (
        label: 'على الكروت',
        value: moneyNoCurrency(data.creditDue, decimals: false),
      ),
    ];
    final List<Widget> children = <Widget>[];
    for (int i = 0; i < cells.length; i++) {
      if (i > 0) {
        children.add(Container(width: 1, height: 32, color: p.line));
      }
      children.add(Expanded(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              cells[i].label,
              style: TextStyle(fontSize: 10.5, color: p.inkSoft),
            ),
            const SizedBox(height: 5),
            MoneyText(
              cells[i].value,
              textDirection: TextDirection.ltr,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: p.ink,
              ),
            ),
          ],
        ),
      ));
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Row(children: children),
    );
  }

  Widget _section(VariantPalette p, String title, String action) {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(18, 0, 18, 10),
      child: Row(
        children: <Widget>[
          Text(
            title,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: p.ink,
            ),
          ),
          const Spacer(),
          Text(
            action,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: p.primary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _accounts(VariantPalette p) {
    if (data.accounts.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18),
        child: Text(
          'مفيش حسابات لسه',
          style: TextStyle(fontSize: 12, color: p.inkSoft),
        ),
      );
    }
    return SizedBox(
      height: 98,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        itemCount: data.accounts.length,
        separatorBuilder: (BuildContext context, int index) =>
            const SizedBox(width: 10),
        itemBuilder: (BuildContext context, int index) =>
            _accountTile(p, data.accounts[index]),
      ),
    );
  }

  Widget _accountTile(VariantPalette p, VariantAccount account) {
    final Color bankColor = account.themeId.isEmpty
        ? p.primary
        : cardThemeFor(account.themeId).primary;
    return Container(
      width: 158,
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: bankColor.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Center(
                  child: Text(
                    account.monogram.isEmpty ? '•' : account.monogram,
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      color: bankColor,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  account.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: p.ink,
                  ),
                ),
              ),
            ],
          ),
          const Spacer(),
          Text(
            '${account.isCreditCard ? 'مستحق' : 'متاح'}'
            '${account.last4.isEmpty ? '' : ' • ${account.last4}'}',
            style: TextStyle(fontSize: 9.5, color: p.inkSoft),
          ),
          const SizedBox(height: 2),
          MoneyText(
            moneyNoCurrency(account.balance),
            textDirection: TextDirection.ltr,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: p.ink,
            ),
          ),
        ],
      ),
    );
  }

  Widget _ledger(BuildContext context, VariantPalette p) {
    final List<VariantTx> rows = data.recent(8);
    final List<Widget> children = <Widget>[];
    for (int i = 0; i < rows.length; i++) {
      if (i > 0) children.add(Hairline(color: p.line));
      children.add(Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: _ledgerRow(context, p, data, rows[i]),
      ));
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Column(children: children),
    );
  }
}

/// صف واحد في الدفتر: نقطة بلون التصنيف، الاسم، سطر تحتيه، والمبلغ.
/// مستخدم في الرئيسية وفي شاشة الحركة كلها، فالصف واحد في المكانين.
Widget _ledgerRow(
  BuildContext context,
  VariantPalette p,
  VariantData data,
  VariantTx tx,
) {
  final Color amountColor = tx.isCredit
      ? AppColors.credit(context)
      : (tx.isTransfer ? p.inkSoft : AppColors.debit(context));
  return Row(
    children: <Widget>[
      Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: tx.category.color,
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              tx.title.isEmpty ? tx.category.label : tx.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: p.ink,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '${tx.category.label} · ${data.accountLine(tx.accountId)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 10, color: p.inkSoft),
            ),
          ],
        ),
      ),
      const SizedBox(width: 8),
      MoneyText(
        tx.signedAmount,
        textDirection: TextDirection.ltr,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: amountColor,
        ),
      ),
    ],
  );
}

/// شريط من لونين: اللي اتصرف، واللي فاضل. النسبة هي النسبة الحقيقية من
/// دخل الشهر، مش من ميزانية مفترضة.
Widget _twoToneBar(VariantPalette p, VariantData data) {
  final int spent = (data.monthProgress * 1000).round().clamp(1, 999);
  return Padding(
    padding: const EdgeInsets.symmetric(horizontal: 18),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: SizedBox(
        height: 10,
        child: Row(
          children: <Widget>[
            Expanded(flex: spent, child: ColoredBox(color: p.ink)),
            Expanded(
              flex: 1000 - spent,
              child: ColoredBox(color: p.primary.withOpacity(0.26)),
            ),
          ],
        ),
      ),
    ),
  );
}

/// شاشة الحركة كلها بنفس منطق الدفتر: مفيش كروت، خطوط رفيعة، ومجموع كل يوم
/// جنبه.
class Variant3Transactions extends StatelessWidget {
  const Variant3Transactions({
    super.key,
    required this.data,
    required this.dark,
  });

  final VariantData data;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final VariantPalette p = dark ? kV3Dark : kV3Light;
    return Theme(
      data: variantTheme(p),
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          backgroundColor: p.background,
          body: SafeArea(
            bottom: false,
            child: Column(
              children: <Widget>[
                _topBar(p),
                _summary(context, p),
                _filters(p),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.only(bottom: 20),
                    children: <Widget>[
                      for (final VariantDay day in data.days) ...<Widget>[
                        _dayLabel(context, p, day),
                        for (int i = 0; i < day.rows.length; i++) ...<Widget>[
                          if (i > 0)
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 18),
                              child: Hairline(color: p.line),
                            ),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 18, vertical: 11),
                            child: _ledgerRow(context, p, data, day.rows[i]),
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          bottomNavigationBar: _FlatBar(palette: p, selected: 0),
        ),
      ),
    );
  }

  Widget _topBar(VariantPalette p) {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(18, 12, 18, 4),
      child: Row(
        children: <Widget>[
          Icon(AppIcons.caretLeft, size: 20, color: p.ink),
          const SizedBox(width: 8),
          Text(
            'دفتر الحركة',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: p.ink,
            ),
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: p.chip,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              '${arabicMonthName(data.now)} ${data.now.year}',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: p.inkSoft,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Icon(AppIcons.magnifyingGlass, size: 19, color: p.inkSoft),
        ],
      ),
    );
  }

  Widget _summary(BuildContext context, VariantPalette p) {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(18, 12, 18, 14),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'صرفت في الشهر',
                    style: TextStyle(fontSize: 10.5, color: p.inkSoft),
                  ),
                  const SizedBox(height: 4),
                  MoneyText(
                    moneyNoCurrency(data.monthSpend),
                    textDirection: TextDirection.ltr,
                    style: TextStyle(
                      fontSize: 22,
                      height: 1.1,
                      fontWeight: FontWeight.w700,
                      color: p.ink,
                    ),
                  ),
                ],
              ),
              const Spacer(),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  Text(
                    'دخل الشهر',
                    style: TextStyle(fontSize: 10.5, color: p.inkSoft),
                  ),
                  const SizedBox(height: 4),
                  MoneyText(
                    moneyNoCurrency(data.monthIncome),
                    textDirection: TextDirection.ltr,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.credit(context),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          _twoToneBar(p, data),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Text(
                '${data.monthTxCount} حركة',
                style: TextStyle(fontSize: 10.5, color: p.inkSoft),
              ),
              const Spacer(),
              Text(
                'باقي ${data.daysLeft} يوم في الشهر',
                style: TextStyle(fontSize: 10.5, color: p.inkSoft),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _filters(VariantPalette p) {
    const List<String> labels = <String>[
      'الكل',
      'مصروفات',
      'دخل',
      'تحويلات',
      'فواتير',
    ];
    return SizedBox(
      height: 36,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        itemCount: labels.length,
        separatorBuilder: (BuildContext context, int index) =>
            const SizedBox(width: 8),
        itemBuilder: (BuildContext context, int index) {
          final bool on = index == 0;
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: on ? p.ink : Colors.transparent,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: on ? p.ink : p.line),
            ),
            child: Text(
              labels[index],
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: on ? FontWeight.w700 : FontWeight.w500,
                color: on ? p.background : p.inkSoft,
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _dayLabel(BuildContext context, VariantPalette p, VariantDay day) {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(18, 14, 18, 4),
      child: Row(
        children: <Widget>[
          Text(
            arabicDateLine(day.day),
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: p.inkSoft,
            ),
          ),
          const Spacer(),
          MoneyText(
            '${day.net >= 0 ? '+' : '-'}${moneyNoCurrency(day.net.abs())}',
            textDirection: TextDirection.ltr,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: day.net >= 0
                  ? AppColors.credit(context)
                  : AppColors.debit(context),
            ),
          ),
        ],
      ),
    );
  }
}

/// شريط سفلي مسطّح بتلات تبويبات — من غير فعل مرتفع. الإضافة مكانها جنب
/// الحاجة اللي بتتضاف.
class _FlatBar extends StatelessWidget {
  const _FlatBar({required this.palette, required this.selected});

  final VariantPalette palette;
  final int selected;

  @override
  Widget build(BuildContext context) {
    final List<({IconData icon, String label})> tabs =
        <({IconData icon, String label})>[
      (icon: AppIcons.house, label: 'الرئيسية'),
      (icon: AppIcons.chartLineUp, label: 'التحليلات'),
      (icon: AppIcons.gearSix, label: 'الإعدادات'),
    ];
    return SizedBox(
      height: 62,
      child: Container(
        decoration: BoxDecoration(
          color: palette.surface,
          border: Border(top: BorderSide(color: palette.line)),
        ),
        padding: const EdgeInsets.only(top: 9, bottom: 8),
        child: Row(
          children: <Widget>[
            for (int i = 0; i < tabs.length; i++)
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      tabs[i].icon,
                      size: 20,
                      color: i == selected ? palette.primary : palette.inkSoft,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      tabs[i].label,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight:
                            i == selected ? FontWeight.w700 : FontWeight.w500,
                        color:
                            i == selected ? palette.primary : palette.inkSoft,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
