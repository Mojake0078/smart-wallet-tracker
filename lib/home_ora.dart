// سطح الرئيسية بهيكل ORA — النسخة اللي محمد اختارها («١»).
//
// ده مش شاشة معاينة: بياخد حسابات الرئيسية وحركاتها من حالة DashboardScreen
// نفسها، وبيفتح شاشات التطبيق الحقيقية (كل العمليات، الفواتير، الأقساط،
// الميزانيات). القديم فضل زي ما هو ورا `kOraHomeEnabled` — بيتفتح بس لما
// العلم يتغيّر، ومحدش بيغيّره غير لما محمد يختار.
//
// الرقم الوحيد اللي الشاشة دي مش بتحسبه هو «تقدر تصرف النهاردة». مفيش أي
// حساب هنا: `AvailableToday` هو المدخل الوحيد للرقم، ولما `lib/money_truth.dart`
// (track 1) ينزل، ناتجه بيتحوّل لـ`AvailableToday` في `_availableTodayForHome`
// في main.dart وخلاص — الشاشة نفسها ما بتتلمسش.
import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_icons.dart';
import 'bank_card_theme.dart';
import 'bank_directory.dart';
import 'categories.dart';
import 'design_variants/variant_kit.dart';
import 'home_layout.dart';
import 'money_format.dart';

/// العلم اللي بيبدّل الرئيسية. مقفول: الرئيسية القديمة زي ما هي.
bool kOraHomeEnabled = false;

/// الرقم اللي بيتعرض فوق، وكل حاجة حواليه.
///
/// [amountText] جاي جاهز من صاحب الرقم (money_truth) — الشاشة بتعرضه زي ما هو
/// ومش بتقرّب ولا بتحسب حاجة. [reasons] هي أسباب صاحب الرقم لما يبقى ناقص
/// بيانات، وبتتعرض زي ما هي كمان.
@immutable
class AvailableToday {
  const AvailableToday({
    required this.amountText,
    this.daysLeftText,
    this.contextText,
    this.progress,
    this.reasons = const <String>[],
  });

  /// المبلغ منسّق وجاهز. '—' لما الرقم لسه مش موصول.
  final String amountText;

  /// «باقي 16 يوم» من صاحب الرقم، مش من تقويم الشاشة.
  final String? daysLeftText;

  /// سطر تحت الرقم زي «صرفت 4,649 من 15,000» — برضه جاي من صاحب الرقم.
  final String? contextText;

  /// نسبة 0..1 لشريط التقدّم، أو null لو مش معروفة.
  final double? progress;

  /// أسباب نقص البيانات، بالكلام اللي بيتقال للمستخدم.
  final List<String> reasons;

  bool get hasAmount => amountText.trim().isNotEmpty && amountText.trim() != '—';
}

/// حركة زي ما الرئيسية بتحتاجها.
@immutable
class HomeTx {
  const HomeTx({
    required this.title,
    required this.type,
    required this.amount,
    required this.category,
    required this.accountLine,
    required this.at,
  });

  final String title;
  final String type;
  final double amount;
  final AppCategory category;
  final String accountLine;
  final DateTime? at;

  bool get isCredit => type == 'credit';

  bool get isTransfer => type == 'transfer';

  String get signedAmount => isTransfer
      ? formatMoney(amount, withCurrency: false)
      : '${isCredit ? '+' : '-'}${formatMoney(amount, withCurrency: false)}';

  factory HomeTx.fromRow(
    Map<String, dynamic> row,
    String Function(int?) accountLine,
  ) {
    return HomeTx(
      title: '${row['title'] ?? ''}'.trim(),
      type: '${row['type'] ?? ''}',
      amount: (row['amount'] as num?)?.toDouble() ?? 0,
      category: categoryFor(row['category']?.toString()),
      accountLine: accountLine((row['account_id'] as num?)?.toInt()),
      at: DateTime.tryParse(
          '${row['received_at'] ?? row['created_at'] ?? ''}'),
    );
  }
}

/// حساب زي ما الرئيسية بتحتاجاه.
@immutable
class HomeAccount {
  const HomeAccount({
    required this.id,
    required this.name,
    required this.monogram,
    required this.last4,
    required this.balance,
    required this.isCreditCard,
    required this.themeId,
  });

  final int id;
  final String name;
  final String monogram;
  final String last4;
  final double balance;
  final bool isCreditCard;
  final String themeId;

  factory HomeAccount.fromRow(Map<String, dynamic> row) {
    final String raw = '${row['bank_name'] ?? ''}'.trim();
    final BankEntry? entry = bankEntryFor(raw);
    return HomeAccount(
      id: (row['id'] as num).toInt(),
      name: entry?.nameAr ?? raw,
      monogram: entry?.monogram ?? '',
      last4: '${row['last4'] ?? ''}',
      balance: (row['balance'] as num?)?.toDouble() ?? 0,
      isCreditCard: row['account_type'] == 'credit_card',
      themeId: bankThemeIdFor(raw),
    );
  }
}

class OraHomeSurface extends StatelessWidget {
  const OraHomeSurface({
    super.key,
    required this.accounts,
    required this.transactions,
    required this.availableToday,
    required this.greeting,
    required this.isDarkMode,
    required this.onOpenAll,
    this.layout = HomeLayout.defaults,
    this.isSyncing = false,
    this.onImportSms,
    this.onToggleTheme,
    this.onAddAccount,
    this.onOpenTransaction,
    this.onOpenAccount,
    this.onLongPressAccount,
    this.onOpenBills,
    this.onOpenInstalments,
    this.onOpenBudgets,
  });

  final List<Map<String, dynamic>> accounts;
  final List<Map<String, dynamic>> transactions;
  final AvailableToday availableToday;
  final String greeting;
  final bool isDarkMode;
  final VoidCallback onOpenAll;

  /// ترتيب الأقسام والستايل، اللي بيتغيّروا من الإعدادات.
  final HomeLayout layout;
  final bool isSyncing;
  final VoidCallback? onImportSms;
  final VoidCallback? onToggleTheme;
  final VoidCallback? onAddAccount;
  final void Function(Map<String, dynamic> row)? onOpenTransaction;
  final void Function(Map<String, dynamic> row)? onOpenAccount;
  final void Function(Map<String, dynamic> row)? onLongPressAccount;
  final VoidCallback? onOpenBills;
  final VoidCallback? onOpenInstalments;
  final VoidCallback? onOpenBudgets;

  VariantPalette get _palette {
    final bool blue = layout.style == kHomeStyleBlue;
    if (isDarkMode) return blue ? kV2Dark : kV1Dark;
    return blue ? kV2Light : kV1Light;
  }

  String _accountLine(int? id) {
    if (id == null) return 'من غير حساب';
    for (final Map<String, dynamic> row in accounts) {
      if ((row['id'] as num?)?.toInt() != id) continue;
      final HomeAccount account = HomeAccount.fromRow(row);
      return account.last4.isEmpty
          ? account.name
          : '${account.name} • ${account.last4}';
    }
    return 'حساب مش موجود';
  }

  @override
  Widget build(BuildContext context) {
    final VariantPalette p = _palette;
    final List<HomeAccount> rows =
        accounts.map(HomeAccount.fromRow).toList();
    final List<HomeTx> recent = transactions
        .take(4)
        .map((Map<String, dynamic> row) => HomeTx.fromRow(row, _accountLine))
        .toList();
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
                    children: _sections(
                      context,
                      p,
                      rows,
                      recent,
                    ),
                  ),
                ),
              ],
            ),
          ),
          bottomNavigationBar: RaisedCenterBar(
            palette: p,
            selected: 0,
            onAdd: onAddAccount,
          ),
        ),
      ),
    );
  }

  /// الأقسام بترتيبها المحفوظ. كل قسم ويدجت لوحده، فالسحب في الإعدادات
  /// بيغيّر الترتيب هنا من غير ما يتلمس أي شكل.
  List<Widget> _sections(
    BuildContext context,
    VariantPalette p,
    List<HomeAccount> rows,
    List<HomeTx> recent,
  ) {
    final Map<HomeSection, List<Widget>> bySection = <HomeSection, List<Widget>>{
      HomeSection.spendToday: <Widget>[_hero(p)],
      HomeSection.accounts: <Widget>[
        SectionHeader(
          title: kHomeSectionTitles[HomeSection.accounts]!,
          palette: p,
          action: rows.isEmpty ? null : 'إدارة',
          actionIcon: AppIcons.caretLeft,
        ),
        _cards(p, rows),
      ],
      HomeSection.quickActions: <Widget>[_quickActions(p)],
      HomeSection.recent: <Widget>[
        SectionHeader(
          title: kHomeSectionTitles[HomeSection.recent]!,
          palette: p,
          action: 'الكل',
          actionIcon: AppIcons.caretLeft,
        ),
        _recent(context, p, recent, transactions.take(4).toList()),
      ],
    };
    final List<Widget> out = <Widget>[];
    for (final HomeSection section in layout.order) {
      final List<Widget> part = bySection[section] ?? const <Widget>[];
      if (part.isEmpty) continue;
      if (out.isNotEmpty) out.add(const SizedBox(height: 18));
      out.addAll(part);
    }
    return out;
  }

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
                  greeting,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: p.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'حساباتك وحركاتك من الرسايل',
                  style: TextStyle(fontSize: 11.5, color: p.inkSoft),
                ),
              ],
            ),
          ),
          if (onImportSms != null)
            _iconChip(
              p,
              isSyncing ? null : AppIcons.arrowsClockwise,
              onImportSms,
            ),
          const SizedBox(width: 8),
          if (onToggleTheme != null)
            _iconChip(
              p,
              isDarkMode ? AppIcons.sun : AppIcons.moon,
              onToggleTheme,
            ),
        ],
      ),
    );
  }

  Widget _iconChip(VariantPalette p, IconData? icon, VoidCallback? onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: p.line),
        ),
        child: icon == null
            ? Padding(
                padding: const EdgeInsets.all(11),
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: p.primary,
                ),
              )
            : Icon(icon, size: 18, color: p.inkSoft),
      ),
    );
  }

  /// البلوك اللي بيجاوب «تقدر تصرف كام النهاردة».
  ///
  /// كل الأرقام هنا جاية جاهزة في [availableToday]. مفيش طرح ولا قسمة في
  /// الشاشة، ولو الرقم مش موصول بتتعرض «—» والأسباب اللي صاحب الرقم بيقولها.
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
              if (availableToday.daysLeftText != null)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: p.heroInk.withOpacity(0.18),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    availableToday.daysLeftText!,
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
          // الرقم زي ما صاحبه بعته. ولو لسه مش موصول بنكتب كده بالكلام،
          // مش شرطة فاضية في مكان أكبر رقم في الشاشة.
          if (availableToday.hasAmount)
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                MoneyText(
                  availableToday.amountText,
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
                    'ج.م',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: p.heroInk.withOpacity(0.8),
                    ),
                  ),
                ),
              ],
            )
          else
            Text(
              'الرقم لسه مش موصول',
              style: TextStyle(
                fontSize: 22,
                height: 1.2,
                fontWeight: FontWeight.w600,
                color: p.heroInk.withOpacity(0.9),
              ),
            ),
          if (availableToday.progress != null) ...<Widget>[
            const SizedBox(height: 14),
            VariantProgress(
              value: availableToday.progress!,
              track: p.heroInk.withOpacity(0.24),
              fill: p.heroInk,
              height: 9,
            ),
          ],
          if (availableToday.contextText != null) ...<Widget>[
            const SizedBox(height: 9),
            Text(
              availableToday.contextText!,
              style: TextStyle(
                fontSize: 11,
                color: p.heroInk.withOpacity(0.85),
              ),
            ),
          ],
          for (final String reason in availableToday.reasons) ...<Widget>[
            const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Icon(
                    AppIcons.info,
                    size: 12,
                    color: p.heroInk.withOpacity(0.8),
                  ),
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    reason,
                    style: TextStyle(
                      fontSize: 10.5,
                      height: 1.5,
                      color: p.heroInk.withOpacity(0.85),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _cards(VariantPalette p, List<HomeAccount> rows) {
    if (rows.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Text(
          'مفيش حسابات لسه — ضيف حساب أو بطاقة من فوق',
          style: TextStyle(fontSize: 12, color: p.inkSoft),
        ),
      );
    }
    final int extra = rows.length - 1;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: SizedBox(
        height: 170,
        child: Stack(
          alignment: Alignment.bottomCenter,
          children: <Widget>[
            if (extra >= 2)
              Positioned(top: 0, left: 24, right: 24, child: _stackEdge(p)),
            if (extra >= 1)
              Positioned(top: 8, left: 12, right: 12, child: _stackEdge(p)),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: accounts.isEmpty || onOpenAccount == null
                  ? null
                  : () => onOpenAccount!(accounts.first),
              onLongPress: accounts.isEmpty || onLongPressAccount == null
                  ? null
                  : () => onLongPressAccount!(accounts.first),
              child: _bankCard(p, rows.first),
            ),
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

  Widget _bankCard(VariantPalette p, HomeAccount account) {
    final BankCardTheme theme = account.themeId.isEmpty
        ? kFallbackCardTheme
        : cardThemeFor(account.themeId);
    final Color top = account.themeId.isEmpty ? p.heroTop : theme.primary;
    final Color bottom =
        account.themeId.isEmpty ? p.heroBottom : theme.secondary;
    return SizedBox(
      height: 152,
      width: double.infinity,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[top, bottom],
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
                const Icon(AppIcons.creditCard,
                    size: 17, color: Colors.white70),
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
                  formatMoney(account.balance, withCurrency: false),
                  textDirection: TextDirection.ltr,
                  style: const TextStyle(
                    fontSize: 22,
                    height: 1.1,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 4),
                const Padding(
                  padding: EdgeInsets.only(bottom: 3),
                  child: Text(
                    'ج.م',
                    style: TextStyle(fontSize: 10.5, color: Colors.white70),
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

  Widget _quickActions(VariantPalette p) {
    final List<({IconData icon, String label, VoidCallback? onTap})> items =
        <({IconData icon, String label, VoidCallback? onTap})>[
      (icon: AppIcons.receipt, label: 'فواتير', onTap: onOpenBills),
      (icon: AppIcons.calendarDots, label: 'الأقساط', onTap: onOpenInstalments),
      (icon: AppIcons.gauge, label: 'الميزانيات', onTap: onOpenBudgets),
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: <Widget>[
          for (final ({IconData icon, String label, VoidCallback? onTap}) item
              in items)
            Expanded(
              child: GestureDetector(
                onTap: item.onTap,
                behavior: HitTestBehavior.opaque,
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
            ),
        ],
      ),
    );
  }

  Widget _recent(
    BuildContext context,
    VariantPalette p,
    List<HomeTx> rows,
    List<Map<String, dynamic>> raw,
  ) {
    if (rows.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Text(
          'مفيش حركات لسه',
          style: TextStyle(fontSize: 12, color: p.inkSoft),
        ),
      );
    }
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
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: i < raw.length && onOpenTransaction != null
                  ? () => onOpenTransaction!(raw[i])
                  : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: _txRow(context, p, rows[i]),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _txRow(BuildContext context, VariantPalette p, HomeTx tx) {
    final Color amountColor = tx.isCredit
        ? AppColors.credit(context)
        : (tx.isTransfer ? p.inkSoft : AppColors.debit(context));
    return Row(
      children: <Widget>[
        CategoryAvatar(category: tx.category, size: 38),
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
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: p.ink,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${tx.category.label} • ${tx.accountLine}',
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
}
