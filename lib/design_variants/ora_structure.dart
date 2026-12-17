// هيكل ORA على شاشتين من تطبيقنا: الرئيسية و«كل العمليات».
//
// الهيكل هو اللي بيتكرر هنا: بلوك فوق بيقول «تقدر تصرف النهاردة» وباقي كام
// يوم وشريط تحته، وصف كروت البنوك بإيقاع واحد، وقايمة عمليات مختصرة، وشريط
// سفلي بفعل مرتفع في النص.
//
// النسختين ١ و٢ بيستخدموا الملف ده نفسه وبيختلفوا في اللوحة بس — وده مقصود:
// الفرق اللي هيشوفه محمد لازم يكون اللون، مش أي حاجة تانية.
//
// مفيش أي أصل أو نص أو تخطيط متاخد من ORA: ده ترتيب مكتوب من الأول بأدوات
// التطبيق (نفس الخط، نفس الكروت، نفس دوال الفلوس).
import 'package:flutter/material.dart';

import '../app_colors.dart';
import '../app_icons.dart';
import '../bank_card_theme.dart';
import '../money_format.dart';
import 'variant_data.dart';
import 'variant_kit.dart';

class OraHomeScreen extends StatelessWidget {
  const OraHomeScreen({
    super.key,
    required this.data,
    required this.palette,
  });

  final VariantData data;
  final VariantPalette palette;

  @override
  Widget build(BuildContext context) {
    final VariantPalette p = palette;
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
                _header(p),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.only(bottom: 18),
                    children: <Widget>[
                      _hero(p),
                      const SizedBox(height: 18),
                      SectionHeader(
                        title: 'بطاقاتك وحساباتك',
                        palette: p,
                        action: 'إدارة',
                        actionIcon: AppIcons.caretLeft,
                      ),
                      _cardStrip(p),
                      const SizedBox(height: 16),
                      _quickActions(p),
                      const SizedBox(height: 18),
                      SectionHeader(
                        title: 'آخر العمليات',
                        palette: p,
                        action: 'الكل',
                        actionIcon: AppIcons.caretLeft,
                      ),
                      _recent(context, p),
                    ],
                  ),
                ),
              ],
            ),
          ),
          bottomNavigationBar: RaisedCenterBar(palette: p, selected: 0),
        ),
      ),
    );
  }

  String get _greeting => data.now.hour < 12 ? 'صباح الخير' : 'مساء الخير';

  Widget _header(VariantPalette p) {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 16, 4),
      child: Row(
        children: <Widget>[
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: p.primary.withOpacity(0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(AppIcons.wallet, size: 20, color: p.primary),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  _greeting,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: p.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${arabicMonthName(data.now)} ${data.now.year} • '
                  'باقي ${data.daysLeft} يوم',
                  style: TextStyle(fontSize: 11.5, color: p.inkSoft),
                ),
              ],
            ),
          ),
          _iconChip(p, AppIcons.bellRinging),
          const SizedBox(width: 8),
          _iconChip(p, AppIcons.magnifyingGlass),
        ],
      ),
    );
  }

  Widget _iconChip(VariantPalette p, IconData icon) => Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: p.line),
        ),
        child: Icon(icon, size: 18, color: p.inkSoft),
      );

  /// البلوك اللي بيجاوب سؤال «تقدر تصرف كام النهاردة».
  Widget _hero(VariantPalette p) {
    return Container(
      margin: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 0),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[p.heroTop, p.heroBottom],
        ),
        borderRadius: BorderRadius.circular(26),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: p.heroTop.withOpacity(0.28),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                'تقدر تصرف النهاردة',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: p.heroInk.withOpacity(0.88),
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: p.heroInk.withOpacity(0.18),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'باقي ${data.daysLeft} يوم',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: p.heroInk,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              MoneyText(
                moneyNoCurrency(data.dailyAllowance, decimals: false),
                textDirection: TextDirection.ltr,
                style: TextStyle(
                  fontSize: 40,
                  height: 1,
                  fontWeight: FontWeight.w700,
                  color: p.heroInk,
                ),
              ),
              const SizedBox(width: 6),
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  kMoneySuffix,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: p.heroInk.withOpacity(0.8),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          VariantProgress(
            value: data.monthProgress,
            track: p.heroInk.withOpacity(0.24),
            fill: p.heroInk,
            height: 9,
          ),
          const SizedBox(height: 9),
          Row(
            children: <Widget>[
              Text(
                'صرفت ${moneyNoCurrency(data.monthSpend, decimals: false)} '
                'من ${moneyNoCurrency(data.monthIncome, decimals: false)}',
                style: TextStyle(
                  fontSize: 11,
                  color: p.heroInk.withOpacity(0.85),
                ),
              ),
              const Spacer(),
              Text(
                'النهاردة ${moneyNoCurrency(data.todaySpend, decimals: false)}',
                style: TextStyle(
                  fontSize: 11,
                  color: p.heroInk.withOpacity(0.85),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _cardStrip(VariantPalette p) {
    if (data.accounts.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Text(
          'مفيش حسابات لسه',
          style: TextStyle(fontSize: 12, color: p.inkSoft),
        ),
      );
    }
    final int extra = data.accounts.length - 1;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: SizedBox(
        height: 170,
        child: Stack(
          alignment: Alignment.bottomCenter,
          children: <Widget>[
            // حرف الكارتين اللي ورا: بيقول إن فيه كروت تانية من غير ما يقطع
            // نص في نص الشاشة. ده نفس منطق «الكروت المتراكبة» اللي في
            // التصميم اللي محمد اختاره.
            if (extra >= 2)
              Positioned(top: 0, left: 24, right: 24, child: _stackEdge(p)),
            if (extra >= 1)
              Positioned(top: 8, left: 12, right: 12, child: _stackEdge(p)),
            _bankCard(p, data.accounts.first),
          ],
        ),
      ),
    );
  }

  Widget _stackEdge(VariantPalette p) => Container(
        height: 152,
        decoration: BoxDecoration(
          color: p.surfaceAlt,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: p.line),
        ),
      );

  Widget _bankCard(VariantPalette p, VariantAccount account) {
    final BankCardLook look = _lookFor(account, p);
    return SizedBox(
      height: 152,
      width: double.infinity,
      child: Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[look.top, look.bottom],
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.18),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  account.monogram.isEmpty ? 'BANK' : account.monogram,
                  style: const TextStyle(
                    fontSize: 11,
                    letterSpacing: 1.2,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
              const Spacer(),
              const Icon(AppIcons.creditCard, size: 17, color: Colors.white70),
            ],
          ),
          const Spacer(),
          Text(
            account.isCreditCard ? 'المستحق على الكارت' : 'الرصيد المتاح',
            style: const TextStyle(fontSize: 10.5, color: Colors.white70),
          ),
          const SizedBox(height: 3),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              MoneyText(
                moneyNoCurrency(account.balance),
                textDirection: TextDirection.ltr,
                style: const TextStyle(
                  fontSize: 22,
                  height: 1.1,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 4),
              Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Text(
                  kMoneySuffix,
                  style: const TextStyle(fontSize: 10.5, color: Colors.white70),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  account.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '•••• ${account.last4}',
                style: const TextStyle(
                  fontSize: 10.5,
                  letterSpacing: 0.8,
                  color: Colors.white70,
                ),
              ),
            ],
          ),
        ],
      ),
      ),
    );
  }

  /// ألوان الكارت من تعريف البنك في التطبيق. لو البنك مالوش تعريف، بنمشي
  /// على لون النسخة بدل ما نخترع لون لبنك حقيقي.
  BankCardLook _lookFor(VariantAccount account, VariantPalette p) {
    if (account.themeId.isEmpty) {
      return BankCardLook(top: p.heroTop, bottom: p.heroBottom);
    }
    final BankCardTheme card = account.card;
    return BankCardLook(top: card.primary, bottom: card.secondary);
  }

  Widget _quickActions(VariantPalette p) {
    final List<({IconData icon, String label})> items =
        <({IconData icon, String label})>[
      (icon: AppIcons.arrowsLeftRight, label: 'تحويل'),
      (icon: AppIcons.receipt, label: 'فواتير'),
      (icon: AppIcons.calendarDots, label: 'الأقساط'),
      (icon: AppIcons.export, label: 'تقرير'),
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: <Widget>[
          for (final ({IconData icon, String label}) item in items)
            Expanded(
              child: Column(
                children: <Widget>[
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: p.chip,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(item.icon, size: 20, color: p.primary),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    item.label,
                    style: TextStyle(fontSize: 11, color: p.inkSoft),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _recent(BuildContext context, VariantPalette p) {
    final List<VariantTx> rows = data.recent(4);
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 12),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: <Widget>[
          for (int i = 0; i < rows.length; i++) ...<Widget>[
            if (i > 0) Hairline(color: p.line, indent: 46),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: txRow(context, p, data, rows[i]),
            ),
          ],
        ],
      ),
    );
  }
}

/// لوني الكارت للبنك.
@immutable
class BankCardLook {
  const BankCardLook({required this.top, required this.bottom});

  final Color top;
  final Color bottom;
}

/// صف حركة واحد. مستخدم في شاشة الرئيسية وفي شاشة كل العمليات، عشان الصف
/// يبقى نفسه في المكانين.
Widget txRow(
  BuildContext context,
  VariantPalette p,
  VariantData data,
  VariantTx tx, {
  double avatar = 38,
}) {
  final Color amountColor = tx.isCredit
      ? AppColors.credit(context)
      : (tx.isTransfer ? p.inkSoft : AppColors.debit(context));
  final String title =
      tx.title.isEmpty ? tx.category.label : tx.title;
  return Row(
    children: <Widget>[
      CategoryAvatar(category: tx.category, size: avatar),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: p.ink,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '${tx.category.label} • ${data.accountLine(tx.accountId)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 10.5, color: p.inkSoft),
            ),
          ],
        ),
      ),
      const SizedBox(width: 8),
      MoneyText(
        tx.signedAmount,
        textDirection: TextDirection.ltr,
        style: TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w700,
          color: amountColor,
        ),
      ),
    ],
  );
}

/// شاشة «كل العمليات» بنفس هيكل ORA: ملخص فوق، بحث، فلتر مقطع، وبعدين
/// القايمة مجمّعة بالأيام في كروت.
class OraTransactionsScreen extends StatelessWidget {
  const OraTransactionsScreen({
    super.key,
    required this.data,
    required this.palette,
  });

  final VariantData data;
  final VariantPalette palette;

  @override
  Widget build(BuildContext context) {
    final VariantPalette p = palette;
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
                _search(p),
                _segments(p),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.only(bottom: 18),
                    children: <Widget>[
                      for (final VariantDay day in data.days) ...<Widget>[
                        _dayHeader(context, p, day),
                        _dayCard(context, p, day),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          bottomNavigationBar: RaisedCenterBar(palette: p, selected: 0),
        ),
      ),
    );
  }

  Widget _topBar(VariantPalette p) {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 16, 6),
      child: Row(
        children: <Widget>[
          Icon(AppIcons.caretLeft, size: 22, color: p.ink),
          const Spacer(),
          Text(
            'كل العمليات',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: p.ink,
            ),
          ),
          const Spacer(),
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: p.line),
            ),
            child: Icon(AppIcons.funnel, size: 17, color: p.inkSoft),
          ),
        ],
      ),
    );
  }

  Widget _summary(BuildContext context, VariantPalette p) {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(20, 8, 20, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'إجمالي المصروفات',
                style: TextStyle(fontSize: 11.5, color: p.inkSoft),
              ),
              const SizedBox(height: 3),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  MoneyText(
                    moneyNoCurrency(data.monthSpend),
                    textDirection: TextDirection.ltr,
                    style: TextStyle(
                      fontSize: 27,
                      height: 1.1,
                      fontWeight: FontWeight.w700,
                      color: p.ink,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: Text(
                      kMoneySuffix,
                      style: TextStyle(fontSize: 11, color: p.inkSoft),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const Spacer(),
          Text(
            '${data.monthTxCount} معاملة',
            style: TextStyle(fontSize: 11.5, color: p.inkSoft),
          ),
        ],
      ),
    );
  }

  Widget _search(VariantPalette p) {
    return Container(
      height: 44,
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.line),
      ),
      child: Row(
        children: <Widget>[
          Icon(AppIcons.magnifyingGlass, size: 17, color: p.inkSoft),
          const SizedBox(width: 8),
          Text(
            'ابحث عن متجر، فئة، أو مبلغ',
            style: TextStyle(fontSize: 12, color: p.inkSoft),
          ),
        ],
      ),
    );
  }

  Widget _segments(VariantPalette p) {
    const List<String> labels = <String>['الكل', 'مصروفات', 'دخل', 'تحويلات'];
    return Container(
      height: 40,
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: p.surfaceAlt,
        borderRadius: BorderRadius.circular(13),
      ),
      child: Row(
        children: <Widget>[
          for (int i = 0; i < labels.length; i++)
            Expanded(
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: i == 0 ? p.surface : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: i == 0
                      ? <BoxShadow>[
                          BoxShadow(
                            color: Colors.black.withOpacity(0.06),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                child: Text(
                  labels[i],
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: i == 0 ? FontWeight.w700 : FontWeight.w500,
                    color: i == 0 ? p.primary : p.inkSoft,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _dayHeader(BuildContext context, VariantPalette p, VariantDay day) {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(20, 12, 20, 6),
      child: Row(
        children: <Widget>[
          Container(
            width: 3,
            height: 12,
            decoration: BoxDecoration(
              color: p.primary,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            arabicDateLine(day.day),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: p.ink,
            ),
          ),
          const Spacer(),
          MoneyText(
            '${day.net >= 0 ? '+' : '-'}${moneyNoCurrency(day.net.abs())}',
            textDirection: TextDirection.ltr,
            style: TextStyle(
              fontSize: 11.5,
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

  Widget _dayCard(BuildContext context, VariantPalette p, VariantDay day) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 12),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: <Widget>[
          for (int i = 0; i < day.rows.length; i++) ...<Widget>[
            if (i > 0) Hairline(color: p.line, indent: 46),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 9),
              child: txRow(context, p, data, day.rows[i], avatar: 36),
            ),
          ],
        ],
      ),
    );
  }
}
