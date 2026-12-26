import 'package:flutter/material.dart';

import 'account_sync.dart';
import 'money_format.dart';
import 'arabic_plural.dart';

class AccountSyncDialog extends StatelessWidget {
  const AccountSyncDialog({super.key, required this.preview});

  final AccountSyncPreview preview;

  /// الجملة الأولى: أرقام حقيقية من المعاينة، مش كلمة «تم».
  ///
  /// المزامنة بتعرض كل الرسايل المخزّنة في كل مرة، فالفرق بين «مفيش رسايل
  /// خالص» و«فيه ٢٥ رسالة ومفيش ولا واحدة طابقت» هو اللي المستخدم محتاج
  /// يعرفه — الأولانية محتاجة استيراد، والتانية محتاجة حساب للبنك الصح.
  String get _summary {
    final p = preview;
    if (p.links.isNotEmpty) {
      return p.storedMessages > 0
          ? '${p.links.length} من ${p.unlinkedMessages} رسالة مخزّنة من غير حساب '
                'ممكن تتربط.'
          : '${arabicTransactionsCount(p.links.length)} ممكن تتربط.';
    }
    if (p.storedMessages == 0) {
      return 'مفيش رسايل مخزّنة في التطبيق. المزامنة بتطابق اللي متسجل، '
          'فاستورد الرسايل الأول من «استيراد من الرسايل القديمة».';
    }
    if (p.unlinkedMessages == 0) {
      return 'كل الرسايل المخزّنة (${p.storedMessages}) مربوطة بحساب. '
          'مفيش حاجة محتاجة مزامنة.';
    }
    return 'المزامنة ماطابقتش ولا رسالة من الـ${p.unlinkedMessages} رسالة '
        'المخزّنة اللي من غير حساب.';
  }

  /// أسباب إن الرسايل دي ماتعرضتش، بعدد كل سبب. مفيش سبب بيتقال لو عدده صفر.
  ///
  /// «مفيش حساب بيطابقها» بتتقسّم بالبنك وآخر الأرقام: ده اللي المستخدم يقدر
  /// يعمل بيه حاجة (يضيف الحساب الناقص)، والعدد لوحده مابيقولش أي حساب.
  List<String> get _reasons {
    final p = preview;
    return <String>[
      if (p.skipCount(AccountSyncSkip.ambiguous) > 0)
        '${p.skipCount(AccountSyncSkip.ambiguous)} بتنفع لأكتر من حساب، '
            'اختارها من «معاملات من غير حساب».',
      if (p.skipCount(AccountSyncSkip.byHand) > 0)
        '${p.skipCount(AccountSyncSkip.byHand)} إنت رابطها أو فكّتها بإيدك، '
            'أو استثنيتها من تعديل الرصيد.',
      if (p.skipCount(AccountSyncSkip.unreadable) > 0)
        '${p.skipCount(AccountSyncSkip.unreadable)} مش رسالة بنكية مفهومة.',
    ];
  }

  /// تفصيل «مفيش حساب بيطابقها»: بنك + آخر أرقام + عدد.
  static const int _maxUnmatchedLines = 5;

  List<Widget> get _unmatchedLines {
    final p = preview;
    if (p.skipCount(AccountSyncSkip.noAccount) == 0) return const <Widget>[];
    final shown = p.unmatched.take(_maxUnmatchedLines).toList();
    final rest = p.unmatched.length - shown.length;
    return <Widget>[
      Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Text(
          '• ${p.skipCount(AccountSyncSkip.noAccount)} مفيش حساب مفتوح بيطابق '
          'بنكها وآخر أرقامها:',
          style: const TextStyle(fontSize: 12),
        ),
      ),
      for (final group in shown)
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 12, bottom: 2),
          child: Text(
            '– ${group.count} رسالة • ${group.bank} • '
            '${group.tail.isEmpty ? 'من غير رقم' : 'آخر أرقام ${group.tail}'}',
            key: Key('sync-unmatched-${group.bank}-${group.tail}'),
            style: const TextStyle(fontSize: 12),
          ),
        ),
      if (rest > 0)
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 12, bottom: 2),
          child: Text(
            '– و$rest مجموعة تانية',
            style: const TextStyle(fontSize: 12),
          ),
        ),
      const Padding(
        padding: EdgeInsets.only(bottom: 4),
        child: Text(
          'ضيف الحساب الناقص، أو اربط الرسايل بإيدك من '
          '«معاملات من غير حساب».',
          style: TextStyle(fontSize: 12),
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final canApply = preview.links.isNotEmpty;
    final compared = preview.accounts.where(
      (a) => a.links > 0 || (a.balance - a.transactionNet).abs() >= 0.01,
    );
    final reasons = _reasons;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: AlertDialog(
        scrollable: true,
        title: const Text('مزامنة الحسابات'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_summary, key: const Key('sync-summary')),
            if (canApply) ...[
              Text(
                'لو عدّلت الرصيد، ${preview.balancesChanged} حساب هيتغيّر رصيده.',
              ),
              const SizedBox(height: 12),
              const Text(
                'الرصيد ممكن يكون شامل المعاملات دي بالفعل. '
                'لو عدّلته، ممكن تتحسب مرتين. لو مش متأكد، اختار «اربط بس».',
              ),
            ],
            if (!canApply) ...[
              ..._unmatchedLines,
              if (reasons.isNotEmpty) const SizedBox(height: 8),
              for (final reason in reasons)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    '• $reason',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
            ],
            for (final a in compared) ...[
              const Divider(height: 24),
              Text(
                '${a.name} • ${a.last4}',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _amount(
                    a.isCreditCard ? 'الحد الحالي' : 'الرصيد الحالي',
                    a.balance,
                  ),
                  _amount('أثر الربط', a.delta, signed: true),
                  _amount('صافي المعاملات', a.transactionNet, signed: true),
                ],
              ),
              if (a.links > 0)
                Text('بعد تعديل الرصيد: ${formatMoney(a.proposedBalance)}'),
              if ((a.balance - a.transactionNet).abs() >= 0.01)
                const Text(
                  'الرصيد الحالي مختلف عن صافي المعاملات. '
                  'لو مش مطابق للبنك، عدّله من الشاشة.',
                ),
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
            // مفيش حاجة هتتطبق: الزر بيقفل بس، ومش بيقول «تم» عشان مايتقريش
            // كأن المزامنة عملت حاجة.
            child: Text(canApply ? 'إلغاء' : 'قفل'),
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

  Widget _amount(String label, double value, {bool signed = false}) {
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
                formatMoney(value, withCurrency: false, showPlus: signed),
                textDirection: TextDirection.ltr,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
