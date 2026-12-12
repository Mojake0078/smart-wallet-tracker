// معاملات المحاكاة: القايمة اللي الاختبار زرعها في السجل الحقيقي، وطريقة
// تشيلها من غير ما تلمس رسالة حقيقية.
//
// الحذف بيمشي في خطوتين: يرجّع أثر كل صف على رصيد حسابه بالمقلوب، وبعدها يحذف
// الصف. الحسابات نفسها بتفضل مكانها — قرارها للمستخدم لوحده.
import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'money_format.dart';

/// صف واحد من معاملات المحاكاة، بالحاجات اللي القرار بيتاخد عليها.
@immutable
class SimulatedRow {
  const SimulatedRow({
    required this.id,
    required this.title,
    required this.type,
    required this.amount,
    required this.accountLabel,
    this.accountId,
  });

  final int id;
  final String title;
  final String type;
  final double amount;

  /// اسم الحساب اللي الصف اتربط بيه، أو '' لو من غير حساب.
  final String accountLabel;
  final int? accountId;

  bool get linked => accountId != null;
}

/// وصف الحذف قبل تنفيذه: كل الصفوف، وكام حساب اتأثر برصيده.
@immutable
class SimulatedCleanupReview {
  const SimulatedCleanupReview({required this.rows});

  final List<SimulatedRow> rows;

  int get total => rows.length;

  /// عدد الحسابات اللي رصيدها هيرجع — مش عدد الصفوف.
  int get accountsMoved =>
      rows.where((SimulatedRow r) => r.linked).map((SimulatedRow r) => r.accountId).toSet().length;

  /// أثر الحذف الصافي على الأرصدة (بالإشارة اللي هتتطبّق).
  double get netBalanceChange => rows.where((SimulatedRow r) => r.linked).fold<double>(
      0,
      (double sum, SimulatedRow r) =>
          sum - (r.type == 'credit' ? r.amount : (r.type == 'transfer' ? 0 : -r.amount)));
}

/// صفحة «معاملات المحاكاة»: بتعدّ، بتورّي، وبتنضّف بعد تأكيد.
class SimulatedTransactionsPage extends StatelessWidget {
  const SimulatedTransactionsPage({
    super.key,
    required this.review,
    required this.onDelete,
  });

  final SimulatedCleanupReview review;

  /// بيرجّع عدد الصفوف اللي اتحذفت، أو null لو القايمة اتغيّرت.
  final Future<int?> Function() onDelete;

  Future<void> _confirmAndDelete(BuildContext context) async {
    final bool? go = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        key: const Key('simulated-cleanup-dialog'),
        scrollable: true,
        title: const Text('حذف معاملات المحاكاة'),
        content: Text(
          'هيتحذف ${review.total} صف اتزرعوا من شاشة الاختبار. '
          'الحذف نهائي، والرسايل الحقيقية مش هتتلمس.\n\n'
          '${review.accountsMoved == 0 ? 'مفيش حساب اتأثر.' : 'أرصدة ${review.accountsMoved} حساب هترجع للي كانت عليه قبل الصفوف دي.'}\n\n'
          'الحسابات نفسها هتفضل موجودة — تقدر تحذفها بنفسك لو مش حساباتك.',
        ),
        actions: <Widget>[
          TextButton(
            key: const Key('simulated-cleanup-cancel'),
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            key: const Key('simulated-cleanup-confirm'),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text('احذف ${review.total} صف'),
          ),
        ],
      ),
    );
    if (go != true || !context.mounted) return;
    final int? removed = await onDelete();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        key: const Key('simulated-cleanup-result'),
        content: Text(removed == null
            ? 'القايمة اتغيّرت، مفيش حاجة اتحذفت. افتح الصفحة تاني.'
            : 'اتحذف $removed صف، والأرصدة رجعت.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('معاملات المحاكاة')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('${review.total} صف',
                      key: const Key('simulated-count'),
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  Text(
                    'دي صفوف اتزرعت من شاشة اختبار الرسايل، ومش رسايل من بنكك. '
                    'بتتحذف كلها مرة واحدة، وكل صف بيرجّع أثره على رصيد حسابه.',
                    style: TextStyle(
                        fontSize: 12, color: AppColors.secondaryText(context)),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    review.accountsMoved == 0
                        ? 'مفيش حساب اتأثر برصيده.'
                        : '${review.accountsMoved} حساب اتأثر برصيده وهيرجع.',
                    key: const Key('simulated-accounts'),
                    style: TextStyle(
                        fontSize: 12, color: AppColors.secondaryText(context)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            for (final SimulatedRow row in review.rows) ...<Widget>[
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(row.title,
                              style: const TextStyle(
                                  fontSize: 13, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 2),
                          Text(
                            row.accountLabel.isEmpty
                                ? 'من غير حساب'
                                : row.accountLabel,
                            style: TextStyle(
                                fontSize: 11,
                                color: AppColors.secondaryText(context)),
                          ),
                        ],
                      ),
                    ),
                    MoneyText(
                      '${row.type == 'credit' ? '+' : '-'}${formatMoney(row.amount, withCurrency: false)}',
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(fontSize: 13),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 10),
            SizedBox(
              height: 48,
              child: FilledButton(
                key: const Key('simulated-delete-all'),
                style: FilledButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.error,
                  foregroundColor: Theme.of(context).colorScheme.onError,
                ),
                onPressed: () => _confirmAndDelete(context),
                child: Text('احذف ${review.total} صف'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
