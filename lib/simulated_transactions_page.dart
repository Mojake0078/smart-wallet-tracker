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

/// حساب من الأربعة اللي زرعهم الاختبار، وحالته.
@immutable
class SeededAccountRow {
  const SeededAccountRow({
    required this.id,
    required this.label,
    required this.removable,
    required this.reason,
  });

  final int id;
  final String label;

  /// بيتحذف مع التنظيف: شكله من الأربعة المزروعين، ومفيش عليه رسالة حقيقية.
  final bool removable;

  /// ليه بيتساب أو اتحذف — بتتعرض للمستخدم.
  final String reason;
}

/// نتيجة التنفيذ: الصفوف اللي اتحذفت، وكل حساب من الأربعة واتعمل فيه إيه.
@immutable
class SimulatedCleanupResult {
  const SimulatedCleanupResult({
    required this.removedRows,
    required this.accounts,
  });

  final int removedRows;

  /// الحسابات بعد التنفيذ: `removable` هنا معناها «اتحذف».
  final List<SeededAccountRow> accounts;

  List<SeededAccountRow> get deletedAccounts =>
      accounts.where((SeededAccountRow a) => a.removable).toList();

  List<SeededAccountRow> get keptAccounts =>
      accounts.where((SeededAccountRow a) => !a.removable).toList();
}

/// وصف الحذف قبل تنفيذه: كل الصفوف، وكام حساب اتأثر برصيده.
@immutable
class SimulatedCleanupReview {
  const SimulatedCleanupReview({
    required this.rows,
    this.seededAccounts = const <SeededAccountRow>[],
  });

  final List<SimulatedRow> rows;

  /// الحسابات اللي شكلها من الأربعة اللي زرعهم الاختبار (ذيل ونوع وبنك).
  final List<SeededAccountRow> seededAccounts;

  List<SeededAccountRow> get removableAccounts =>
      seededAccounts.where((SeededAccountRow a) => a.removable).toList();

  List<SeededAccountRow> get keptAccounts =>
      seededAccounts.where((SeededAccountRow a) => !a.removable).toList();

  int get total => rows.length;

  /// عدد الحسابات اللي رصيدها هيرجع — مش عدد الصفوف.
  int get accountsMoved => rows
      .where((SimulatedRow r) => r.linked)
      .map((SimulatedRow r) => r.accountId)
      .toSet()
      .length;

  /// أثر الحذف الصافي على الأرصدة (بالإشارة اللي هتتطبّق).
  double get netBalanceChange => rows
      .where((SimulatedRow r) => r.linked)
      .fold<double>(
        0,
        (double sum, SimulatedRow r) =>
            sum -
            (r.type == 'credit'
                ? r.amount
                : (r.type == 'transfer' ? 0 : -r.amount)),
      );
}

/// صفحة «معاملات المحاكاة»: بتعدّ، بتورّي، وبتنضّف بعد تأكيد.
class SimulatedTransactionsPage extends StatelessWidget {
  const SimulatedTransactionsPage({
    super.key,
    required this.review,
    required this.onDelete,
  });

  final SimulatedCleanupReview review;

  /// بيرجّع نتيجة التنفيذ، أو null لو القايمة اتغيّرت.
  final Future<SimulatedCleanupResult?> Function() onDelete;

  Future<void> _confirmAndDelete(BuildContext context) async {
    final String accountsText = <String>[
      if (review.removableAccounts.isNotEmpty)
        'وهيتحذف ${review.removableAccounts.length} حساب زرعه الاختبار وماعليهوش أي رسالة حقيقية.',
      if (review.keptAccounts.isNotEmpty)
        '${review.keptAccounts.length} حساب عليه رسالة حقيقية — هيفضل زي ما هو.',
      'أي حساب تاني بتاعك مش هيتلمس.',
    ].join('\n');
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
          '$accountsText',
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
    final SimulatedCleanupResult? result = await onDelete();
    if (!context.mounted) return;
    if (result == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          key: Key('simulated-cleanup-result'),
          content: Text('القايمة اتغيّرت، مفيش حاجة اتحذفت. افتح الصفحة تاني.'),
        ),
      );
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        key: const Key('simulated-cleanup-summary'),
        scrollable: true,
        title: const Text('تم التنظيف'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('اتحذف ${result.removedRows} صف، والأرصدة رجعت.'),
            const SizedBox(height: 10),
            for (final SeededAccountRow account in result.accounts)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  '• ${account.label}: ${account.reason}',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
          ],
        ),
        actions: <Widget>[
          TextButton(
            key: const Key('simulated-cleanup-done'),
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('تمام'),
          ),
        ],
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
                color: Theme.of(context).colorScheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    '${review.total} صف',
                    key: const Key('simulated-count'),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'دي صفوف اتزرعت من شاشة اختبار الرسايل، ومش رسايل من بنكك. '
                    'بتتحذف كلها مرة واحدة، وكل صف بيرجّع أثره على رصيد حسابه.',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.secondaryText(context),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    review.accountsMoved == 0
                        ? 'مفيش حساب اتأثر برصيده.'
                        : '${review.accountsMoved} حساب اتأثر برصيده وهيرجع.',
                    key: const Key('simulated-accounts'),
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.secondaryText(context),
                    ),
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
                  color: Theme.of(context).colorScheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            row.title,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            row.accountLabel.isEmpty
                                ? 'من غير حساب'
                                : row.accountLabel,
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.secondaryText(context),
                            ),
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
