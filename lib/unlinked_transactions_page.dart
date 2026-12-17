import 'package:flutter/material.dart';

import 'bank_directory.dart';
import 'money_format.dart';
import 'unlinked_transactions.dart';

/// اتجاه اسم المعاملة: لاتيني = LTR عشان علامة القطع تقع في آخر الاسم،
/// وعربي = زي ما هو (RTL).
TextDirection _titleDirection(String title) {
  for (final int code in title.trim().runes) {
    if (code >= 0x41 && code <= 0x5A || code >= 0x61 && code <= 0x7A) {
      return TextDirection.ltr;
    }
    if (code >= 0x0600 && code <= 0x06FF) return TextDirection.rtl;
  }
  return TextDirection.rtl;
}

class UnlinkedTransactionsPage extends StatefulWidget {
  const UnlinkedTransactionsPage(
      {super.key,
      required this.load,
      required this.assign,
      required this.undo,
      required this.effect});

  final Future<UnlinkedSnapshot> Function() load;
  final Future<ManualAccountReceipt?> Function(
      List<TransactionRow>, TransactionRow?) assign;
  final Future<bool> Function(ManualAccountReceipt) undo;
  final double Function(String, double) effect;

  @override
  State<UnlinkedTransactionsPage> createState() =>
      _UnlinkedTransactionsPageState();
}

class _UnlinkedTransactionsPageState extends State<UnlinkedTransactionsPage> {
  late Future<UnlinkedSnapshot> _snapshot = widget.load();
  final _selected = <int>{};
  bool _busy = false;

  int _id(TransactionRow row) => row['id'] as int;

  void _refresh() => setState(() {
        _selected.clear();
        _snapshot = widget.load();
      });

  void _notify(String message, {SnackBarAction? action}) =>
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message), action: action));

  String _accountLabel(TransactionRow account) {
    final kind = switch (account['account_type']) {
      'credit_card' => 'بطاقة ائتمان',
      'debit_card' => 'بطاقة خصم',
      'wallet' => 'محفظة',
      _ => 'حساب بنكي',
    };
    return '${bankDisplayName(account['bank_name'] as String)} • ${account['last4']} ($kind)';
  }

  String _date(TransactionRow row) {
    final date = DateTime.tryParse('${row['received_at'] ?? row['created_at']}')
        ?.toLocal();
    if (date == null) return 'تاريخ غير متاح';
    String two(int value) => value.toString().padLeft(2, '0');
    return '${two(date.day)}/${two(date.month)}/${date.year}';
  }

  Future<void> _pick(
      UnlinkedSnapshot snapshot, List<TransactionRow> rows) async {
    if (_busy || rows.isEmpty) return;
    setState(() => _busy = true);
    try {
      final choice = await showDialog<int>(
          context: context,
          builder: (context) => AlertDialog(
                scrollable: true,
                title: const Text('اختار حساب'),
                content: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text('${rows.length} معاملة. مفيش حساب متحدد تلقائي.'),
                  if (snapshot.accounts.isEmpty)
                    const Text(
                        'مفيش حسابات مفتوحة. ضيف حساب من الرئيسية الأول.'),
                  for (final account in snapshot.accounts)
                    ListTile(
                        key: Key('manual-account-${_id(account)}'),
                        title: Text(_accountLabel(account)),
                        onTap: () => Navigator.of(context).pop(_id(account))),
                  ListTile(
                      title: const Text('سيبها من غير حساب'),
                      onTap: () => Navigator.of(context).pop(-1)),
                ]),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('إلغاء'))
                ],
              ));
      if (!mounted || choice == null) return;
      final account = choice == -1
          ? null
          : snapshot.accounts.singleWhere((row) => _id(row) == choice);
      if (account == null &&
          rows.every((row) => row['manual_account_choice'] == 1)) {
        _notify('المعاملات دي متسابة من غير حساب بالفعل.');
        return;
      }
      final delta = rows.fold<double>(
          0,
          (sum, row) =>
              sum +
              widget.effect(
                  row['type'] as String, (row['amount'] as num).toDouble()));
      final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
                scrollable: true,
                title: Text(account == null
                    ? 'سيبها من غير حساب'
                    : 'ربط المعاملات بالحساب'),
                content: account == null
                    ? const Text(
                        'هتفضل من غير حساب، والمزامنة مش هتربطها تلقائي. تقدر تربطها بإيدك بعدين. الرصيد مش هيتغيّر.')
                    : Text(
                        '${rows.length} معاملة على ${_accountLabel(account)}.\n'
                        'أثر الربط: ${formatMoney(delta, showPlus: true)}\n'
                        'قبل الربط: ${formatMoney(account['balance'] as num)}\n'
                        'بعد الربط: ${formatMoney((account['balance'] as num) + delta)}\n\n'
                        'لو الرصيد شامل المعاملات دي أصلاً، الربط ممكن يحسبها مرتين.'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('إلغاء')),
                  FilledButton(
                      onPressed: () => Navigator.of(context).pop(true),
                      child: Text(account == null
                          ? 'سيبها من غير حساب'
                          : 'اربط وعدّل الرصيد')),
                ],
              ));
      if (!mounted || confirmed != true) return;
      final receipt = await widget.assign(rows, account);
      if (!mounted) return;
      _refresh();
      if (receipt == null) {
        _notify('البيانات اتغيّرت. راجع القائمة واختار تاني.');
        return;
      }
      _notify(
          account == null
              ? 'اتسابت من غير حساب.'
              : 'اتربطت ${receipt.rowsBefore.length} معاملة.',
          action:
              SnackBarAction(label: 'تراجع', onPressed: () => _undo(receipt)));
    } catch (_) {
      if (mounted) _notify('التغيير ماكملش. جرّب تاني.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _undo(ManualAccountReceipt receipt) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final undone = await widget.undo(receipt);
      if (!mounted) return;
      _refresh();
      _notify(undone
          ? 'التغيير اتلغى.'
          : 'مقدرناش نتراجع من غير ما نمسح تغييرات أحدث.');
    } catch (_) {
      if (mounted) _notify('التراجع ماكملش.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('معاملات من غير حساب')),
        body: FutureBuilder<UnlinkedSnapshot>(
            future: _snapshot,
            builder: (context, result) {
              if (result.hasError) {
                return Center(
                    child: TextButton(
                        onPressed: _refresh,
                        child: const Text('التحميل ماكملش. جرّب تاني')));
              }
              if (result.connectionState != ConnectionState.done ||
                  !result.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final snapshot = result.data!;
              if (snapshot.rows.isEmpty) {
                return const Center(child: Text('مفيش معاملات من غير حساب.'));
              }
              return Column(children: [
                Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                        '${snapshot.rows.length} معاملة. افتح واحدة أو علّم على كذا معاملة.')),
                Expanded(
                    child: ListView.builder(
                        itemCount: snapshot.rows.length,
                        itemBuilder: (context, index) {
                          final row = snapshot.rows[index];
                          final id = _id(row);
                          final type = row['type'] as String;
                          final amount = (row['amount'] as num).toDouble();
                          final sender =
                              (row['source_sender'] as String?)?.trim() ?? '';
                          return ListTile(
                            key: Key('unlinked-row-$id'),
                            leading: Checkbox(
                                key: Key('unlinked-select-$id'),
                                semanticLabel: 'اختيار ${row['title']}',
                                value: _selected.contains(id),
                                onChanged: _busy
                                    ? null
                                    : (yes) => setState(() {
                                          if (yes == true) {
                                            _selected.add(id);
                                          } else {
                                            _selected.remove(id);
                                          }
                                        })),
                            // اسم لاتيني في سطر عربي بيتقصّ من الشمال،
                            // فبيتقري كأنه اسمين. الاتجاه بيتحدد من أول حرف.
                            title: Text('${row['title']}',
                                textDirection: _titleDirection('${row['title']}'),
                                maxLines: 2, overflow: TextOverflow.ellipsis),
                            subtitle: Text(
                                '${_date(row)}\nالمرسل: ${sender.isEmpty ? 'غير معروف' : sender}',
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis),
                            trailing: Text(
                                formatMoney(type == 'debit' ? -amount : amount,
                                    showPlus: type == 'credit',
                                    withCurrency: true),
                                textDirection: TextDirection.ltr),
                            onTap: _busy ? null : () => _pick(snapshot, [row]),
                          );
                        })),
                if (_selected.isNotEmpty)
                  SafeArea(
                      top: false,
                      child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: FilledButton(
                              onPressed: _busy
                                  ? null
                                  : () => _pick(
                                      snapshot,
                                      snapshot.rows
                                          .where((row) =>
                                              _selected.contains(_id(row)))
                                          .toList()),
                              child: Text(
                                  'اختار حساب للمحدد (${_selected.length})')))),
              ]);
            }),
      ));
}
