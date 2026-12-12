import 'package:flutter/material.dart';

import 'account_sync.dart';
import 'money_format.dart';

class AccountSyncDialog extends StatelessWidget {
  const AccountSyncDialog({super.key, required this.preview});

  final AccountSyncPreview preview;

  @override
  Widget build(BuildContext context) {
    final canApply = preview.links.isNotEmpty;
    final compared = preview.accounts.where((a) =>
        a.links > 0 ||
        (!a.isCreditCard && (a.balance - a.transactionNet).abs() >= 0.01));
    return Directionality(
      textDirection: TextDirection.rtl,
      child: AlertDialog(
        scrollable: true,
        title: const Text('مزامنة الحسابات'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(canApply
                ? '${preview.links.length} معاملة ممكن تتربط. '
                    'لو عدّلت الرصيد، ${preview.balancesChanged} حساب هيتغيّر رصيده.'
                : 'مفيش معاملات جديدة قدرنا نطابقها بحساب.'),
            if (canApply) ...[
              const SizedBox(height: 12),
              const Text('الرصيد ممكن يكون شامل المعاملات دي بالفعل. '
                  'لو عدّلته، ممكن تتحسب مرتين. لو مش متأكد، اختار «اربط بس».'),
            ],
            for (final a in compared) ...[
              const Divider(height: 24),
              Text('${a.name} • ${a.last4}',
                  style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _amount(a.isCreditCard ? 'الحد الحالي' : 'الرصيد الحالي',
                      a.balanceKnown ? a.balance : null),
                  _amount('أثر الربط', a.delta, signed: true),
                  _amount('صافي المعاملات', a.transactionNet, signed: true),
                ],
              ),
              if (a.links > 0 && a.isCreditCard)
                const Text('الربط مش هيغيّر الحد المتاح للبطاقة.'),
              if (a.links > 0 && !a.isCreditCard)
                Text('بعد تعديل الرصيد: ${formatMoney(a.proposedBalance)}'),
              if (!a.isCreditCard &&
                  (a.balance - a.transactionNet).abs() >= 0.01)
                const Text('الرصيد الحالي مختلف عن صافي المعاملات. '
                    'لو مش مطابق للبنك، عدّله من الشاشة.'),
            ],
            if (compared.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Text('صافي المعاملات بعد الربط للمراجعة، مش رصيد البنك.'),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(canApply ? 'إلغاء' : 'تمام'),
          ),
          if (canApply) ...[
            TextButton(
              onPressed: () =>
                  Navigator.of(context).pop(AccountSyncMode.linkOnly),
              child: const Text('اربط بس'),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.of(context).pop(AccountSyncMode.linkAndAdjust),
              child: const Text('اربط وعدّل الرصيد'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _amount(String label, double? value, {bool signed = false}) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsetsDirectional.only(end: 4, bottom: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 36,
              child: Text(label, style: const TextStyle(fontSize: 11)),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                  value == null
                      ? 'غير معروف'
                      : formatMoney(value,
                          withCurrency: false, showPlus: signed),
                  textDirection: TextDirection.ltr,
                  style: const TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }
}
