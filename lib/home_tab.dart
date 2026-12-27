// تاب الرئيسية: كارت الرصيد، صف الإذن، كارت الأقساط، أقسام المحفظة، وقايمة
// أحدث المعاملات. اتقال من lib/main.dart في بند ٥٦ مرحلة ٧ كودجت مستقلة
// بباراميترات صريحة بدل ما يقرا حقول الـState.
import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'categories.dart';
import 'design_tokens.dart';
import 'instalments.dart';
import 'instalments_page.dart';
import 'money_format.dart';
import 'money_truth.dart';
import 'operation_label.dart';
import 'sms_permission.dart';
import 'spend_today_card.dart';
import 'text_direction.dart';

class HomeTab extends StatelessWidget {
  const HomeTab({
    super.key,
    required this.totalBalance,
    required this.income,
    required this.expense,
    required this.spendToday,
    required this.monthEnd,
    required this.onExplainSpendToday,
    required this.scrollController,
    required this.smsAccessRow,
    required this.plans,
    required this.onOpenInstalments,
    required this.walletSections,
    required this.txHeader,
    required this.transactions,
    required this.visibleTransactions,
    required this.smsAccessMissing,
    required this.onOpenTransaction,
    required this.bankMark,
    required this.onResetTxFilter,
    required this.txHasMore,
    required this.txLoadingMore,
  });

  final double totalBalance;
  final double income;
  final double expense;
  final SpendToday? spendToday;
  final MonthEndProjection? monthEnd;
  final VoidCallback onExplainSpendToday;
  final ScrollController scrollController;

  /// صف إذن الرسائل، جاهز من الشاشة (بيتخفي لوحده لما الإذن مظبوط).
  final Widget smsAccessRow;

  final List<InstalmentPlan> plans;
  final VoidCallback onOpenInstalments;

  /// أقسام المحفظة (الكاروسيل وصفوف الحسابات وزر الإضافة) جاهزة من الشاشة.
  final List<Widget> walletSections;

  /// هيدر قسم المعاملات (العنوان وأزرار الكل/التصفية).
  final Widget txHeader;

  final List<Map<String, dynamic>> transactions;
  final List<Map<String, dynamic>> visibleTransactions;
  final bool smsAccessMissing;
  final ValueChanged<Map<String, dynamic>> onOpenTransaction;
  final Widget Function(String? sender) bankMark;
  final VoidCallback onResetTxFilter;
  final bool txHasMore;
  final bool txLoadingMore;

  @override
  Widget build(BuildContext context) {
  // مفتاح للقايمة: اختبار المصفوفة بيلفّ لحد «الكل» تحت، ومحتاج يعرف
  // يلفّ أي Scrollable بدل ما يخمّن.
  return ListView(
    key: const Key('home-list'),
    controller: scrollController,
    padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
    children: [
      // الرقم الأول في الشاشة: تقدر تصرف كام النهاردة. إجمالي الرصيد تحته
      // لأنه الحقيقة اللي الرقم مبني عليها، مش السؤال اللي المستخدم بيسأله.
      if (spendToday != null) ...<Widget>[
        SpendTodayCard(
          data: spendToday!,
          monthEnd: monthEnd,
          onExplain: onExplainSpendToday,
        ),
        const SizedBox(height: 14),
      ],
      Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              DesignTokens.of(context).hero,
              DesignTokens.of(context).heroEnd,
            ],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
          borderRadius: BorderRadius.circular(AppRadius.hero),
          boxShadow: [
            BoxShadow(
              color: DesignTokens.of(context).hero.withValues(alpha: 0.35),
              blurRadius: 16,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          children: [
            const Text(
              'إجمالي الرصيد المتاح',
              style: TextStyle(color: Colors.white70, fontSize: 13),
            ),
            const SizedBox(height: 6),
            MoneyText(
              formatMoney(totalBalance),
              textDirection: TextDirection.ltr,
              style: const TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      vertical: 8,
                      horizontal: 10,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.22),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.arrow_upward,
                          color: Color(0xFF34D399),
                          size: 16,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: AlignmentDirectional.center,
                            child: MoneyText(
                              'إضافة: +${formatMoney(income, decimals: false)}',
                              style: const TextStyle(
                                color: Color(0xFF34D399),
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      vertical: 8,
                      horizontal: 10,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.22),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.arrow_downward,
                          color: Color(0xFFF87171),
                          size: 16,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: AlignmentDirectional.center,
                            child: MoneyText(
                              'خصم: -${formatMoney(expense, decimals: false)}',
                              style: const TextStyle(
                                color: Color(0xFFF87171),
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'من الحسابات المربوطة فقط',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white70, fontSize: 11),
            ),
            const SizedBox(height: 10),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 6,
              runSpacing: 4,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.32),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.white.withOpacity(0.18)),
                  ),
                  // الشريحة دي بتقول الحقيقة ولا حاجة: لو الإذن ناقص، الرسايل مش بتتقرا
                  // فعلاً، و«نشط» ساعتها كانت هتطمن المستخدم على حاجة مش شغالة.
                  child: Text(
                    smsAccessMissing
                        ? SmsAccessText.trackingPaused
                        : SmsAccessText.trackingActive,
                    style: TextStyle(
                      color: smsAccessMissing
                          ? const Color(0xFFFDE68A)
                          : const Color(0xFF6EE7B7),
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.32),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.white.withOpacity(0.18)),
                  ),
                  // شريحة واحدة معناها واحد: الحفظ محلي. «متصل» كانت بتخلط حالة الشبكة
                  // بالخصوصية في نفس الشريحة.
                  child: Text(
                    '● حفظ محلي 100%',
                    style: TextStyle(
                      color: const Color(0xFFBFDBFE),
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      // صف الإذن تحت كارت الرصيد على طول: أول حاجة المستخدم يشوفها لو
      // التطبيق مش بيقرا رسايله، مش محتاجة سكرول ولا بحث في الإعدادات.
      // لما الإذن مظبوط الصف مش بيترسم خالص.
      smsAccessRow,
      // الكارت بيتحط تحت كارت الرصيد على طول، والـ٢٢ اللي بعده هي نفس
      // المسافة اللي كانت بين الرصيد وقسم البطاقات قبل ما الكارت يتولد.
      // لما مفيش خطط الكارت مش بيترسم، والمسافة بتفضل زي ما هي.
      // الكارت دايماً موجود: من غيره أول خطة تقسيط ماليهاش طريق من
      // الواجهة.
      InstalmentsHomeCard(plans: plans, onTap: onOpenInstalments),
      const SizedBox(height: 22),
      SectionHeader(title: 'بطاقاتك وحساباتك'),
      const SizedBox(height: 12),
      // المحفظة بقت جزء من الرئيسية: الكاروسيل وصفوف الحسابات وزر الإضافة
      // كلهم هنا، مش في تبويب لوحدهم.
      ...walletSections,
      const SizedBox(height: 22),
      txHeader,
      const SizedBox(height: 6),
      if (transactions.isNotEmpty && visibleTransactions.isEmpty)
        Card(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: <Widget>[
                const Text('مفيش معاملات تطابق التصفية دي.'),
                const SizedBox(height: 8),
                TextButton(
                  key: const Key('tx-filter-empty-reset'),
                  onPressed: onResetTxFilter,
                  child: const Text('اعرض كل المعاملات'),
                ),
              ],
            ),
          ),
        )
      else if (transactions.isEmpty)
        Card(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            // الفاضي وإحنا مش بنقرا مش زي الفاضي في أسبوع هادي. لو الإذن
            // ناقص، السطر بيقول كده بدل ما يعدّي الفاضي على إنه مفيش حركة.
            child: Text(
              smsAccessMissing ? SmsAccessText.emptyNoPermission : 'لا توجد معاملات مسجّلة بعد. ستظهر هنا معاملاتك بعد استيراد رسائل البنك.',
            ),
          ),
        )
      else
        ...visibleTransactions.map((tx) {
          final bool isCredit = tx['type'] == 'credit';
          final bool isTransfer = tx['type'] == 'transfer';
          final AppCategory cat = categoryFor(tx['category']?.toString());
          // التحويل بين حساباتك مش دخل ولا مصروف، فبياخد لون محايد ومن غير
          // إشارة + أو -.
          final Color amountColor = isTransfer
              ? AppColors.secondaryText(context)
              : (isCredit
                    ? AppColors.credit(context)
                    : AppColors.debit(context));
          final String title = (tx['title'] ?? '').toString();
          return GestureDetector(
            onTap: () => onOpenTransaction(tx),
            child: Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: cat.color.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(cat.icon, color: cat.color, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // شارة البنك جنب الاسم على نفس السطر، مش مربع تاني في
                        // أول الصف: المربع الكبير فضل لأيقونة التصنيف.
                        Row(
                          children: [
                            bankMark(tx['source_sender']?.toString()),
                            const SizedBox(width: 6),
                            // على ٣٢٠ الاسم اللاتيني كان بيتكسر في نص الكلمة
                            // («CARREFOU / R EGYPT»)، ولما خليته LTR طلع بره
                            // مساحته فوق المبلغ لأن الكلمة الطويلة مابتقبلش
                            // تتقص. الحل زي اسم البنك على الكارت: سطر واحد
                            // بيصغر لحد ما يدخل، والاتجاه LTR للأسماء
                            // اللاتينية عشان الاسم يتقري من أوله.
                            Flexible(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: AlignmentDirectional.centerStart,
                                child: Text(
                                  title,
                                  maxLines: 1,
                                  textDirection: textDirectionFor(title),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        // السطر التاني مابيكررش العنوان: لما العنوان يكون نوع
                        // العملية («سحب ATM») مفيش تصنيف تحتيه يتقال.
                        Text(
                          isOperationTitle(title)
                              ? 'رسالة SMS'
                              : '${cat.label} • رسالة SMS',
                          style: TextStyle(
                            color: AppColors.secondaryText(context),
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  MoneyText(
                    '${isTransfer ? '' : (isCredit ? '+' : '-')}${formatMoney(tx['amount'] as num, withCurrency: false)}',
                    textDirection: TextDirection.ltr,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                      color: amountColor,
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      // آخر القايمة: بتقول إن فيه معاملات أقدم لسه مااتحمّلتش، وبتفضل
      // موجودة طول ما فيه حاجة تحتها عشان السحب ميبقاش تخمين.
      if (txHasMore)
        Padding(
          padding: const EdgeInsets.only(top: 4, bottom: 18),
          child: Center(
            child: Text(
              txLoadingMore
                  ? 'بيحمّل معاملات أقدم…'
                  : 'لسه فيه معاملات أقدم — اسحب لتحميل المزيد',
              key: const Key('tx-load-more'),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                color: AppColors.secondaryText(context),
              ),
            ),
          ),
        ),
    ],
  );
  }
}
