/// شاشة كشف الحساب — البند 62.
///
/// محمد، ١٧ ديسمبر ٢٠٢٦: «عايز لما ادوس علي الحساب أو الكارت يجيلي كشف حساب
/// بالدخل والمصروف والتاريخ». الشاشة دي هي اللي الضغط بيوصلها: رأس بالحساب
/// ورصيده، وتلات أرقام (دخل، مصروف، صافي)، وفلتر شهور، وبعدهم الحركات مجمّعة
/// بالأيام من الأحدث للأقدم.
///
/// الشاشة ما بتحسبش أرقام من عندها: التحميل بيجيها من `loadAccountStatement`
/// (في `account_statement.dart`)، فالإجماليات وترتيب التواريخ بيتحسبوا في مكان
/// واحد، والاختبارات بتتأكد منهم على قاعدة حقيقية.
library;

import 'package:flutter/material.dart';

import '../../app_colors.dart';
import '../../app_icons.dart';
import '../../bank_directory.dart';
import '../../bank_logo.dart';
import '../../categories.dart';
import '../../money_format.dart';
import 'account_statement.dart';

/// دالة تحميل الكشف: بتاخد الشهر المطلوب (أو null للكل) وترجّع الكشف.
typedef StatementLoader = Future<AccountStatement> Function(StatementMonth? month);

class AccountStatementScreen extends StatefulWidget {
  const AccountStatementScreen({
    super.key,
    required this.load,
    this.accountTitle,
  });

  final StatementLoader load;

  /// اسم الحساب للعنوان وقت التحميل، قبل ما صف الحساب يوصل من القاعدة.
  final String? accountTitle;

  @override
  State<AccountStatementScreen> createState() => _AccountStatementScreenState();
}

class _AccountStatementScreenState extends State<AccountStatementScreen> {
  StatementMonth? _month;
  late Future<AccountStatement> _future = widget.load(_month);

  void _pick(StatementMonth? month) {
    if (month == _month) return;
    setState(() {
      _month = month;
      _future = widget.load(month);
    });
  }

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          appBar: AppBar(title: const Text('كشف حساب')),
          body: FutureBuilder<AccountStatement>(
            future: _future,
            builder: (BuildContext context,
                AsyncSnapshot<AccountStatement> async) {
              if (async.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              final AccountStatement? statement = async.data;
              if (statement == null) {
                return const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('مقدرناش نقرا حركات الحساب ده. جرّب تفتح الشاشة تاني.'),
                );
              }
              return _body(context, statement);
            },
          ),
        ),
      );

  Widget _body(BuildContext context, AccountStatement statement) {
    final List<StatementDay> days = statement.days;
    return ListView(
      key: const Key('statement-screen'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: <Widget>[
        _header(context, statement),
        const SizedBox(height: 12),
        _totals(context, statement),
        if (statement.transferCount > 0) ...<Widget>[
          const SizedBox(height: 8),
          Text(
            'التحويلات بين حساباتك (${statement.transferCount}) '
            'بتظهر في الكشف ومش داخلة في الدخل ولا المصروف.',
            key: const Key('statement-transfer-note'),
            style: TextStyle(
                fontSize: 11.5, color: AppColors.secondaryText(context)),
          ),
        ],
        const SizedBox(height: 8),
        // الرقم فوق مخزّن على الحساب، والصافي تحت محسوب من الحركات المعروضة.
        // الاتنين صح، بس مش نفس الحاجة: كارت الائتمان رقمه مديونية، والصافي
        // دخل ومصروف. السطر بيقول ده بدل ما المستخدم يستنى إنهم يتساووا.
        Text(
          'الرصيد فوق رقم الحساب نفسه زي ما هو مسجّل. الصافي دخل الحركات '
          'المعروضة ناقص مصروفها، فمش لازم يساوي الرصيد.',
          key: const Key('statement-reconcile-note'),
          style: TextStyle(
              fontSize: 11.5,
              height: 1.5,
              color: AppColors.secondaryText(context)),
        ),
        if (statement.months.isNotEmpty) ...<Widget>[
          const SizedBox(height: 12),
          _monthFilter(context, statement),
        ],
        const SizedBox(height: 12),
        if (statement.isEmpty)
          _empty(context, statement)
        else
          for (final StatementDay day in days) _daySection(context, day),
      ],
    );
  }

  /// رأس الشاشة: علامة البنك، واسم الحساب، وآخر أرقامه، والرصيد الحالي.
  ///
  /// على الشاشات الضيقة (٣٦٠dp) الرصيد بينزل تحت الاسم بدل ما يزاحمه: جنب
  /// بعضهم الاتنين كانوا بيقصّوا آخر أربع أرقام والمبلغ.
  Widget _header(BuildContext context, AccountStatement statement) {
    final String name = bankDisplayName(statement.bankName);
    final bool narrow = MediaQuery.sizeOf(context).width < 400;
    final Widget nameBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          name.isEmpty ? 'حساب' : name,
          key: const Key('statement-account-name'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
        ),
        const SizedBox(height: 3),
        Text(
          '${_kindLabel(statement.accountType)} •••• ${statement.last4}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
              fontSize: 11.5, color: AppColors.secondaryText(context)),
        ),
      ],
    );
    final Widget balanceBlock = Column(
      crossAxisAlignment:
          narrow ? CrossAxisAlignment.start : CrossAxisAlignment.end,
      children: <Widget>[
        Text(statement.balanceLabel,
            key: const Key('statement-balance-label'),
            style:
                TextStyle(fontSize: 11, color: AppColors.secondaryText(context))),
        const SizedBox(height: 2),
        MoneyText(
          formatMoney(statement.balance),
          key: const Key('statement-balance'),
          maxLines: 1,
          textDirection: TextDirection.ltr,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
        ),
      ],
    );
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: <Widget>[
          BankLogoBadge(
            number: bankNumberFor(statement.bankName),
            // حروف قصيرة (٣ بحد أقصى) زي صف الحساب في الرئيسية: الاسم اللاتيني
            // الكامل (VODAFONE) مش بيدخل في مربع ٤٠.
            monogram: bankMonogram(statement.bankName),
            arabicName: name,
            size: 40,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: narrow
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      nameBlock,
                      const SizedBox(height: 6),
                      balanceBlock,
                    ],
                  )
                : nameBlock,
          ),
          if (!narrow) ...<Widget>[
            const SizedBox(width: 8),
            balanceBlock,
          ],
        ],
      ),
    );
  }

  /// تلات أرقام: الدخل، المصروف، والصافي — على كل الحركات المعروضة.
  Widget _totals(BuildContext context, AccountStatement statement) {
    Widget tile(String label, String value, Color color, Key key) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 11.5,
                        color: AppColors.secondaryText(context))),
                const SizedBox(height: 4),
                // المبلغ بيتصغّر بدل ما يتقصّ: «5,564.74 ج.م» في تلت الشاشة
                // على ٣٦٠dp كان بيطلع «5,564.74 …».
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: MoneyText(
                    value,
                    key: key,
                    maxLines: 1,
                    textDirection: TextDirection.ltr,
                    style: TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 14, color: color),
                  ),
                ),
              ],
            ),
          ),
        );
    return Row(
      children: <Widget>[
        tile('دخل', formatMoney(statement.income), AppColors.credit(context),
            const Key('statement-income')),
        const SizedBox(width: 8),
        tile('مصروف', formatMoney(statement.expense), AppColors.debit(context),
            const Key('statement-expense')),
        const SizedBox(width: 8),
        tile(
          'الصافي',
          formatMoney(statement.net, showPlus: true),
          statement.net < 0 ? AppColors.debit(context) : AppColors.credit(context),
          const Key('statement-net'),
        ),
      ],
    );
  }

  /// فلتر الشهور: «كل الشهور» + الشهور اللي الحساب ده فيه حركات.
  Widget _monthFilter(BuildContext context, AccountStatement statement) {
    Widget chip(String label, bool selected, VoidCallback onTap, Key key) =>
        Padding(
          padding: const EdgeInsetsDirectional.only(end: 8),
          child: ChoiceChip(
            key: key,
            label: Text(label),
            selected: selected,
            onSelected: (_) => onTap(),
          ),
        );
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsetsDirectional.only(start: 2, end: 2),
      child: Row(
        children: <Widget>[
          chip('كل الشهور', statement.month == null, () => _pick(null),
              const Key('statement-month-all')),
          for (final StatementMonth month in statement.months)
            chip(month.label, statement.month == month, () => _pick(month),
                Key('statement-month-${month.key}')),
        ],
      ),
    );
  }

  Widget _daySection(BuildContext context, StatementDay day) {
    final String label = day.day == null
        ? 'بدون تاريخ'
        : '${day.day!.day} ${kStatementMonths[day.day!.month - 1]} ${day.day!.year}';
    final String key = day.day == null
        ? 'statement-day-none'
        : 'statement-day-${day.day!.year}-'
            '${day.day!.month.toString().padLeft(2, '0')}-'
            '${day.day!.day.toString().padLeft(2, '0')}';
    return Container(
      key: Key(key),
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(AppIcons.calendarDots,
                  size: 15, color: AppColors.secondaryText(context)),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 12.5, fontWeight: FontWeight.bold),
                ),
              ),
              if (day.income > 0 || day.expense > 0)
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerEnd,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        // نفس شكل صفوف اليوم تحته بالظبط: التسمية عربي،
                        // والمبلغ نص لاتيني في سطر LTR زي `_row`. قبل كده
                        // كان نص واحد، فـ«ج.م» كانت تطلع قبل الرقم.
                        if (day.income > 0) ...<Widget>[
                          _daySumLabel(context, 'دخل'),
                          _daySumAmount(context, day.income, isIncome: true),
                        ],
                        if (day.income > 0 && day.expense > 0)
                          _daySumLabel(context, ' · '),
                        if (day.expense > 0) ...<Widget>[
                          _daySumLabel(context, 'مصروف'),
                          _daySumAmount(context, day.expense, isIncome: false),
                        ],
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          for (final StatementRow row in day.rows) _row(context, row),
        ],
      ),
    );
  }

  Widget _daySumLabel(BuildContext context, String text) => Padding(
        padding: const EdgeInsetsDirectional.only(start: 4, end: 2),
        child: Text(
          text,
          style: TextStyle(
              fontSize: 10.5, color: AppColors.secondaryText(context)),
        ),
      );

  /// مبلغ اليوم بإشارته، بنفس عُرف الصف: + للدخل و- للمصروف.
  Widget _daySumAmount(BuildContext context, double amount,
          {required bool isIncome}) =>
      MoneyText(
        '${isIncome ? '+' : '-'}${formatMoney(amount)}',
        textDirection: TextDirection.ltr,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
          color: isIncome
              ? AppColors.credit(context)
              : AppColors.debit(context),
        ),
      );

  /// حركة واحدة: التصنيف، وعنوانها، ومبلغها بإشارته.
  Widget _row(BuildContext context, StatementRow row) {
    final AppCategory category = categoryFor(row['category']?.toString());
    final String type = (row['type'] ?? '').toString();
    final bool neutral = isStatementNeutralTransfer(row);
    final bool isIncome = !neutral && type == 'credit';
    final double amount = (row['amount'] as num?)?.toDouble() ?? 0;
    final Color color = neutral
        ? AppColors.secondaryText(context)
        : (isIncome ? AppColors.credit(context) : AppColors.debit(context));
    final String sign = neutral ? '' : (isIncome ? '+' : '-');
    return Padding(
      key: Key('statement-row-${row['id']}'),
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: <Widget>[
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: category.color.withOpacity(0.14),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(category.icon, size: 16, color: category.color),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  (row['title'] ?? '').toString(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 2),
                Text(
                  neutral ? 'تحويل بين حساباتك' : category.nameAr,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 10.5, color: AppColors.secondaryText(context)),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          MoneyText(
            '$sign${formatMoney(amount)}',
            textDirection: TextDirection.ltr,
            style: TextStyle(
                fontSize: 13, fontWeight: FontWeight.w700, color: color),
          ),
        ],
      ),
    );
  }

  /// الحساب اللي مالهوش حركات، والشهر اللي مالهوش حركات — الاتنين فاضيين،
  /// ومش نفس الكلام: واحد بيستنى أول رسالة، والتاني عنده حركات في شهر تاني.
  Widget _empty(BuildContext context, AccountStatement statement) {
    final bool monthEmpty = statement.month != null && statement.months.isNotEmpty;
    return Container(
      key: const Key('statement-empty'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(AppIcons.receipt,
                  size: 18, color: AppColors.secondaryText(context)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  monthEmpty
                      ? 'مفيش حركات في ${statement.month!.label}'
                      : 'مفيش حركات على الحساب ده لسه',
                  key: const Key('statement-empty-title'),
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            monthEmpty
                ? 'الحساب فيه حركات في شهور تانية. اختار شهر من الفوق أو اعرض الكل.'
                : 'كل رسالة بنك تتطابق مع الحساب ده هتظهر هنا: الدخل والمصروف والتاريخ. '
                    'لو عندك رسايل قديمة، شغّل «مزامنة الحسابات» من الإعدادات.',
            key: const Key('statement-empty-note'),
            style: TextStyle(
                fontSize: 12, height: 1.6, color: AppColors.secondaryText(context)),
          ),
          if (monthEmpty)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                key: const Key('statement-empty-show-all'),
                onPressed: () => _pick(null),
                child: const Text('اعرض كل الشهور'),
              ),
            ),
        ],
      ),
    );
  }

  static String _kindLabel(String type) {
    switch (type) {
      case 'credit_card':
        return 'بطاقة ائتمان';
      case 'debit_card':
        return 'حساب جاري';
      case 'wallet':
        return 'محفظة إلكترونية';
      case 'bank_current':
        return 'حساب جاري';
      case 'bank_savings':
        return 'حساب توفير';
      default:
        return 'حساب بنكي';
    }
  }
}
