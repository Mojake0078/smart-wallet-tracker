// شاشة البند ٢٧: «علّم مدفوع» بلمسة واحدة على أي التزام.
//
// الالتزامات جاية من `commitments.dart` (أقساط + اشتراكات) بنفس ترتيب شاشة
// الالتزامات، والعلامة من جدولنا. اللمسة بتحفظ علامة للشهر، ومابتلمسش
// الحركات: المصروف بيسجّل من رسالة البنك، والتعليم هنا علامة إن الالتزام
// اتدفع خلاص.
import 'package:flutter/material.dart';

import '../../app_icons.dart';
import '../../instalments.dart' show relativeDaysLabel, shortArabicDate;
import 'paid_marks.dart';
import 'store.dart';
import 'ui.dart';

class PaidMarksPage extends StatefulWidget {
  const PaidMarksPage({
    super.key,
    required this.repository,
    this.now,
    this.title = 'علّم مدفوع',
  });

  final ObligationsRepository repository;

  /// «النهاردة» اللي الشاشة بتحسب عليه. الافتراضي ساعة الفتح، واللقطات
  /// بتثبّتها عشان الصورة متتحركش كل يوم.
  final DateTime? now;
  final String title;

  @override
  State<PaidMarksPage> createState() => _PaidMarksPageState();
}

class _PaidMarksPageState extends State<PaidMarksPage> {
  bool _loading = true;
  List<PaidMark> _marks = <PaidMark>[];
  List<BillRow> _rows = <BillRow>[];
  BillSummary _summary = const BillSummary(
    count: 0,
    paidCount: 0,
    total: 0,
    paidTotal: 0,
    lateCount: 0,
  );
  final Set<String> _expenseSeen = <String>{};

  DateTime get _now => widget.now ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final ObligationSources sources = await widget.repository
        .loadObligationSources();
    final List<PaidMark> marks = await widget.repository.loadMarks();
    final List<BillRow> rows =
        billRows(
          plans: sources.plans,
          subscriptions: sources.subscriptions,
          marks: marks,
          now: _now,
        )..sort((BillRow a, BillRow b) {
          if (a.paid != b.paid) return a.paid ? 1 : -1;
          return a.dueDate.compareTo(b.dueDate);
        });
    final Set<String> seen = <String>{
      for (final BillRow row in rows)
        if (expenseAlreadyRecorded(
          bill: row,
          transactions: sources.transactions,
        ))
          '${row.kind.id}:${row.sourceId}:${row.periodKey}',
    };
    if (!mounted) return;
    setState(() {
      _marks = marks;
      _rows = rows;
      _summary = billSummary(rows, _now);
      _expenseSeen
        ..clear()
        ..addAll(seen);
      _loading = false;
    });
  }

  Future<void> _markPaid(BillRow row) async {
    final MarkPaidResult result = markPaid(
      marks: _marks,
      kind: row.kind,
      sourceId: row.sourceId,
      periodKey: row.periodKey,
      amount: row.amount,
      now: _now,
    );
    if (result.outcome == MarkPaidOutcome.alreadyPaid) {
      _snack(
        '«${row.name}» معلّم مدفوع بالفعل لشهر ${_periodLabel(row.dueDate)}.',
      );
      return;
    }
    final MarkPaidOutcome outcome = await widget.repository.saveMark(
      result.marks.last,
    );
    if (outcome == MarkPaidOutcome.alreadyPaid) {
      await _load();
      _snack('«${row.name}» معلّم مدفوع بالفعل.');
      return;
    }
    await _load();
    _snack(
      'اتعلّم مدفوع: «${row.name}» — من غير ما يتسجل مصروف.',
      action: SnackBarAction(
        label: 'تراجع',
        onPressed: () async {
          await widget.repository.deleteMark(result.marks.last);
          await _load();
        },
      ),
    );
  }

  void _snack(String text, {SnackBarAction? action}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text), action: action));
  }

  String _periodLabel(DateTime date) => shortArabicDate(date);

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    return OraScreen(
      title: widget.title,
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 28),
                children: <Widget>[
                  _summaryCard(colors),
                  const SizedBox(height: 10),
                  const OraNote(
                    'التعليم بيسجّل إن الالتزام اتدفع، ومابيضيفش مصروف. '
                    'المصروف بيتسجل من رسالة البنك أو من شاشة الحركات — '
                    'فمفيش خصم مرتين لنفس الدفعة.',
                  ),
                  const SizedBox(height: 14),
                  if (_rows.isEmpty)
                    const OraEmptyState(
                      icon: AppIcons.receipt,
                      title: 'مفيش التزامات في المدى ده',
                      subtitle:
                          'الأقساط والاشتراكات اللي جاية في الشهر الجاي '
                          'هتظهر هنا، وتقدر تعلّمها مدفوعة بلمسة.',
                    )
                  else ...<Widget>[
                    const OraSectionTitle('الالتزامات'),
                    for (final BillRow row in _rows) ...<Widget>[
                      _billCard(row, colors),
                      const SizedBox(height: 8),
                    ],
                  ],
                ],
              ),
            ),
    );
  }

  Widget _summaryCard(ColorScheme colors) {
    return OraCard(
      child: Row(
        children: <Widget>[
          Expanded(child: _stat('متبقي', _summary.remaining, colors.error)),
          Container(width: 1, height: 34, color: colors.outlineVariant),
          Expanded(
            child: _stat('اتعلم مدفوع', _summary.paidTotal, colors.primary),
          ),
          Container(width: 1, height: 34, color: colors.outlineVariant),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'الحالة',
                  style: TextStyle(
                    fontSize: 11,
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _summary.lateCount > 0
                      ? '${_summary.lateCount} متأخر من ${_summary.count}'
                      : '${_summary.paidCount} مدفوع من ${_summary.count}',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: _summary.lateCount > 0
                        ? colors.error
                        : colors.onSurface,
                  ),
                ),
              ],
            ),
          ),
        ],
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

  Widget _billCard(BillRow row, ColorScheme colors) {
    final String key = '${row.kind.id}:${row.sourceId}:${row.periodKey}';
    final bool hasExpense = _expenseSeen.contains(key);
    final int days = row.daysLeft(_now);
    final Color stateColor = row.paid
        ? colors.primary
        : (days < 0 ? colors.error : colors.onSurfaceVariant);
    return OraCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 38,
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: colors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  row.mark,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: colors.primary,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      row.name,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${row.kind.arabicLabel} · ${shortArabicDate(row.dueDate)}'
                      ' · ${relativeDaysLabel(row.dueDate, _now)}',
                      style: TextStyle(
                        fontSize: 11,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              OraMoney(row.amount, size: 14),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              if (row.paid)
                OraPill(
                  'مدفوع',
                  color: colors.primary,
                  icon: AppIcons.checkCircle,
                )
              else if (days < 0)
                OraPill('متأخر', color: colors.error, icon: AppIcons.warning)
              else
                OraPill(
                  'مستحق',
                  color: stateColor,
                  icon: AppIcons.clockCounterClockwise,
                ),
              const Spacer(),
              if (!row.paid)
                FilledButton(
                  key: Key(
                    'mark-paid-${row.kind.id}-${row.sourceId}-${row.periodKey}',
                  ),
                  onPressed: () => _markPaid(row),
                  style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: const Text('علّم مدفوع'),
                ),
            ],
          ),
          if (hasExpense) ...<Widget>[
            const SizedBox(height: 8),
            const OraNote(
              'فيه حركة مصروف بنفس المبلغ في الشهر ده — يعني الدفعة مسجّلة '
              'عندك خلاص.',
              icon: AppIcons.info,
            ),
          ],
        ],
      ),
    );
  }
}
