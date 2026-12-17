import 'package:flutter/material.dart';

import '../../money_format.dart';

/// Visible only after a test run. The rows are from the closed scratch DB,
/// never the user's ledger and never offered for import.
class SmsSimulationResults extends StatelessWidget {
  const SmsSimulationResults({
    super.key,
    required this.rows,
    required this.saved,
    required this.rejected,
  });

  final List<Map<String, Object?>> rows;
  final int saved;
  final int rejected;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: AlertDialog(
      scrollable: true,
      title: const Text('نتيجة المحاكاة'),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('دي معاملات اختبار فقط. حساباتك وأرصدتك ما اتغيّرتش.'),
            const SizedBox(height: 8),
            Text('المسجلة: $saved • المستبعدة: $rejected'),
            if (rows.isNotEmpty) const Divider(height: 24),
            for (final row in rows) _ResultRow(row: row),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('تمام'),
        ),
      ],
    ),
  );
}

class _ResultRow extends StatelessWidget {
  const _ResultRow({required this.row});
  final Map<String, Object?> row;

  @override
  Widget build(BuildContext context) {
    final when = DateTime.tryParse('${row['received_at'] ?? ''}');
    final amount = (row['amount'] as num?) ?? 0;
    final debit = row['type'] == 'debit';
    final credit = row['type'] == 'credit';
    final time = when == null
        ? ''
        : ' • \u2066${when.day}/${when.month}/${when.year} '
              '${when.hour.toString().padLeft(2, '0')}:${when.minute.toString().padLeft(2, '0')}\u2069';
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${row['title']}',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          MoneyText(
            formatMoney(debit ? -amount : amount, showPlus: credit),
            textDirection: TextDirection.ltr,
          ),
          Text(
            '${debit
                ? 'خصم'
                : credit
                ? 'إضافة'
                : 'تحويل'}$time',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
