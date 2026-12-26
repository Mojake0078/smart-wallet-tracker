// شاشة البند ٣١: سلف لأشخاص بدفعات ونصيب.
//
// كل سلفة: شخص، والمبلغ اللي دفعته، ونصيبك انت منه. اللي على الشخص =
// المبلغ + الزيادات − نصيبك − اللي رجّعه. ومصروفك = نصيبك بس.
import 'package:flutter/material.dart';

import '../../app_icons.dart';
import '../../digits.dart';
import '../../instalments.dart' show shortArabicDate;
import '../../money_format.dart';
import 'loans.dart';
import 'store.dart';
import 'ui.dart';

class LoansPage extends StatefulWidget {
  const LoansPage({super.key, required this.repository, this.now});

  final ObligationsRepository repository;
  final DateTime? now;

  @override
  State<LoansPage> createState() => _LoansPageState();
}

class _LoansPageState extends State<LoansPage> {
  bool _loading = true;
  List<Loan> _loans = <Loan>[];

  DateTime get _now => widget.now ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final List<Loan> items = await widget.repository.loadLoans();
    if (!mounted) return;
    setState(() {
      _loans = sortedLoans(items);
      _loading = false;
    });
  }

  Future<void> _create() async {
    final Loan? draft = await showOraSheet<Loan>(
      context,
      builder: (BuildContext sheetContext) => _LoanSheet(now: _now),
    );
    if (draft == null) return;
    await widget.repository.saveLoan(draft);
    await _load();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('السلفة اتسجلت.')));
  }

  Future<void> _addEvent(Loan loan, LoanEventKind kind) async {
    final double? amount = await showOraSheet<double>(
      context,
      builder: (BuildContext sheetContext) =>
          _EventSheet(loan: loan, kind: kind),
    );
    if (amount == null) return;
    await widget.repository.addLoanEvent(
      loanId: loan.id,
      kind: kind,
      amount: amount,
      at: _now,
    );
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    final LoanSummary summary = loanSummary(_loans);
    return OraScreen(
      title: 'السلف',
      floatingAction: FloatingActionButton.extended(
        key: const Key('loan-add'),
        elevation: 0,
        onPressed: _loading ? null : _create,
        icon: const Icon(AppIcons.handHeart, size: 18),
        label: const Text('سلفة جديدة'),
      ),
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 90),
                children: <Widget>[
                  OraCard(
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: _stat(
                            'مصروفك',
                            summary.myExpense,
                            colors.onSurface,
                          ),
                        ),
                        Container(
                          width: 1,
                          height: 34,
                          color: colors.outlineVariant,
                        ),
                        Expanded(
                          child: _stat(
                            'على الناس',
                            summary.outstanding,
                            colors.error,
                          ),
                        ),
                        Container(
                          width: 1,
                          height: 34,
                          color: colors.outlineVariant,
                        ),
                        Expanded(
                          child: _stat(
                            'رجّعوا',
                            summary.repaid,
                            colors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  const OraNote(
                    'مصروفك هو نصيبك انت بس. الباقي سلفة على الشخص، '
                    'مابيتحسبش مصروف ليك.',
                  ),
                  const SizedBox(height: 14),
                  if (_loans.isEmpty)
                    const OraEmptyState(
                      icon: AppIcons.handHeart,
                      title: 'مفيش سلف',
                      subtitle:
                          'سجّل اللي دفعته لحد، ونصيبك انت منه، '
                          'والتطبيق يتابع اللي عليه واللي رجّعه.',
                    )
                  else ...<Widget>[
                    const OraSectionTitle('السلف'),
                    for (final Loan loan in _loans) ...<Widget>[
                      _loanCard(loan),
                      const SizedBox(height: 8),
                    ],
                  ],
                ],
              ),
            ),
    );
  }

  Widget _stat(String label, double value, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 2),
        OraMoney(value, size: 14, color: color),
      ],
    );
  }

  Widget _loanCard(Loan loan) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    return OraCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      loan.person,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'دفعت ${shortArabicDate(loan.openedAt)} · '
                      'نصيبك ${formatMoney(loan.myShare)}',
                      style: TextStyle(
                        fontSize: 11,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              OraPill(
                loan.settled ? 'خلصت' : 'مفتوحة',
                color: loan.settled ? colors.primary : colors.onSurfaceVariant,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'عليه دلوقتي',
                      style: TextStyle(
                        fontSize: 11,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    OraMoney(
                      loan.outstanding,
                      size: 15,
                      color: loan.settled ? colors.primary : colors.error,
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'مصروفك',
                      style: TextStyle(
                        fontSize: 11,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    OraMoney(loan.myExpense, size: 13),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'رجّع',
                      style: TextStyle(
                        fontSize: 11,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    OraMoney(loan.repayments, size: 13),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: loan.repayProgress,
              minHeight: 6,
              backgroundColor: colors.outlineVariant.withValues(alpha: 0.4),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: <Widget>[
              TextButton.icon(
                key: Key('loan-increase-${loan.id}'),
                onPressed: () => _addEvent(loan, LoanEventKind.increase),
                icon: const Icon(AppIcons.arrowDown, size: 16),
                label: const Text('زيادة'),
              ),
              TextButton.icon(
                key: Key('loan-repay-${loan.id}'),
                onPressed: () => _addEvent(loan, LoanEventKind.repayment),
                icon: const Icon(AppIcons.arrowUUpLeft, size: 16),
                label: const Text('سداد'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// شيت سلفة جديدة.
class _LoanSheet extends StatefulWidget {
  const _LoanSheet({required this.now});

  final DateTime now;

  @override
  State<_LoanSheet> createState() => _LoanSheetState();
}

class _LoanSheetState extends State<_LoanSheet> {
  final TextEditingController _person = TextEditingController();
  final TextEditingController _total = TextEditingController();
  final TextEditingController _share = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _person.dispose();
    _total.dispose();
    _share.dispose();
    super.dispose();
  }

  void _save() {
    final double? total = double.tryParse(normalizeDigits(_total.text).trim());
    final String shareRaw = normalizeDigits(_share.text).trim();
    final double? share = shareRaw.isEmpty ? 0 : double.tryParse(shareRaw);
    final Loan draft = Loan(
      id: 0,
      person: _person.text.trim(),
      principal: total ?? 0,
      myShare: share ?? -1,
      openedAt: widget.now,
    );
    final List<String> problems = loanProblems(draft);
    if (problems.isNotEmpty) {
      setState(() => _error = problems.first);
      return;
    }
    Navigator.of(context).pop(draft);
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text(
              'سلفة جديدة',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            OraField(controller: _person, label: 'اسم الشخص'),
            OraField(
              controller: _total,
              label: 'المبلغ اللي دفعته',
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              prefix: 'ج.م ',
            ),
            OraField(
              controller: _share,
              label: 'نصيبك انت من المبلغ',
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              prefix: 'ج.م ',
              hint: 'الباقي بيتحسب سلفة عليه',
            ),
            if (_error != null) ...<Widget>[
              Text(
                _error!,
                style: TextStyle(color: colors.error, fontSize: 12),
              ),
              const SizedBox(height: 8),
            ],
            OraPrimaryButton(label: 'احفظ السلفة', onPressed: _save),
          ],
        ),
      ),
    );
  }
}

/// شيت حركة (زيادة أو سداد).
class _EventSheet extends StatefulWidget {
  const _EventSheet({required this.loan, required this.kind});

  final Loan loan;
  final LoanEventKind kind;

  @override
  State<_EventSheet> createState() => _EventSheetState();
}

class _EventSheetState extends State<_EventSheet> {
  final TextEditingController _amount = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  void _save() {
    final double? amount = double.tryParse(
      normalizeDigits(_amount.text).trim(),
    );
    if (amount == null) {
      setState(() => _error = 'اكتب مبلغ.');
      return;
    }
    final String? problem = loanEventProblem(widget.loan, widget.kind, amount);
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    Navigator.of(context).pop(amount);
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              '${widget.kind.arabicLabel} — ${widget.loan.person}',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            OraNote('عليه دلوقتي ${formatMoney(widget.loan.outstanding)}'),
            const SizedBox(height: 10),
            OraField(
              controller: _amount,
              label: 'المبلغ',
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              prefix: 'ج.م ',
            ),
            if (_error != null) ...<Widget>[
              Text(
                _error!,
                style: TextStyle(color: colors.error, fontSize: 12),
              ),
              const SizedBox(height: 8),
            ],
            OraPrimaryButton(label: 'سجّل', onPressed: _save),
          ],
        ),
      ),
    );
  }
}
