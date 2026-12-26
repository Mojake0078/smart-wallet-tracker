/// شاشة «قفل اليوم» — البند 55.
///
/// تلات كروت فوق بعض: حالة النهارده وزرار القفل، والسلسلة، ودرجة صحة الفلوس
/// بمحاورها. القفل بيتحفظ في مكان التخزين اللي بيتوصّل من برّه (`app_meta` في
/// التطبيق)، فالشاشة نفسها ما تعرفش قاعدة البيانات.
///
/// والدرجة مابتظهرش من غير أساس: لما محور يبقى ناقص، الشاشة بتقول ناقصه إيه
/// بدل ما تحسبه صفر — الصفر بيبقى حكم، والناقص بيبقى سبب.
library;

import 'package:flutter/material.dart';

import '../../app_colors.dart';
import '../../app_icons.dart';
import '../../money_format.dart';
import '../../spending.dart';
import 'insight_day_close.dart';
import 'insight_snapshot.dart';
import 'insight_ui.dart';

class InsightDayCloseScreen extends StatefulWidget {
  const InsightDayCloseScreen({
    super.key,
    required this.load,
    required this.store,
  });

  final Future<InsightSnapshot> Function() load;
  final DayCloseStore store;

  @override
  State<InsightDayCloseScreen> createState() => _InsightDayCloseScreenState();
}

class _InsightDayCloseScreenState extends State<InsightDayCloseScreen> {
  late final Future<InsightSnapshot> _snapshot = widget.load();
  DayCloseBook? _book;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    widget.store.load().then((DayCloseBook book) {
      if (mounted) setState(() => _book = book);
    });
  }

  Future<void> _close(InsightSnapshot snapshot) async {
    if (_busy) return;
    setState(() => _busy = true);
    final DayCloseBook book = _book ?? const DayCloseBook.empty();
    final DayCloseBook next = book.withClose(closeDayFrom(snapshot));
    await widget.store.save(next);
    if (!mounted) return;
    setState(() {
      _book = next;
      _busy = false;
    });
  }

  Future<void> _undo(InsightSnapshot snapshot) async {
    if (_busy) return;
    setState(() => _busy = true);
    final DayCloseBook book = _book ?? const DayCloseBook.empty();
    final DayCloseBook next = book.withoutDay(snapshot.now);
    await widget.store.save(next);
    if (!mounted) return;
    setState(() {
      _book = next;
      _busy = false;
    });
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(title: const Text('قفل اليوم')),
      body: FutureBuilder<InsightSnapshot>(
        future: _snapshot,
        builder: (BuildContext context, AsyncSnapshot<InsightSnapshot> async) {
          if (async.connectionState != ConnectionState.done || _book == null) {
            return const Center(child: CircularProgressIndicator());
          }
          final InsightSnapshot? snapshot = async.data;
          if (snapshot == null) {
            return const Padding(
              padding: EdgeInsets.all(16),
              child: InsightEmptyState(
                title: 'مقدرناش نقرا بياناتك',
                note: 'جرّب تفتح الشاشة تاني.',
              ),
            );
          }
          return _body(context, snapshot, _book!);
        },
      ),
    ),
  );

  Widget _body(
    BuildContext context,
    InsightSnapshot snapshot,
    DayCloseBook book,
  ) {
    final DayClose? today = book.of(snapshot.now);
    final DayStreak streak = streakOf(book, snapshot.now);
    final HealthScore health = moneyHealth(snapshot);
    final PeriodTotals todayTotals = periodTotals(
      snapshot.transactions,
      insightDayRange(snapshot.now),
    );
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: <Widget>[
        InsightCard(
          key: const Key('insight-day-today'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      'النهارده ${insightDateAr(snapshot.now)}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  InsightChip(
                    text: today == null ? 'مفتوح' : 'مقفول',
                    color: today == null
                        ? AppColors.secondaryText(context)
                        : AppColors.credit(context),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  _figure(
                    context,
                    'صرفت',
                    today?.spent ?? todayTotals.expenseGross,
                  ),
                  _figure(context, 'دخل', today?.income ?? todayTotals.income),
                  _figure(context, 'الصافي', today?.net ?? todayTotals.net),
                ],
              ),
              const SizedBox(height: 12),
              if (today == null)
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    key: const Key('insight-day-close-button'),
                    onPressed: _busy ? null : () => _close(snapshot),
                    icon: const Icon(AppIcons.checkCircle, size: 18),
                    label: const Text('اقفل يومك'),
                  ),
                )
              else
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'اتقفل ${insightDateTimeAr(today.closedAt)} على '
                      '${today.count} حركة.',
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.6,
                        color: AppColors.secondaryText(context),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton(
                        key: const Key('insight-day-undo-button'),
                        onPressed: _busy ? null : () => _undo(snapshot),
                        child: const Text('رجّع القفل'),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
        const InsightNote(
          'القفل بيحفظ حالة اليوم زي ما هي دلوقتي. لو سجلت حركة بعد القفل، '
          'ارجع القفل واقفله تاني عشان الرقم يبقى صح.',
          icon: AppIcons.info,
        ),
        const InsightSectionTitle('السلسلة'),
        InsightCard(
          key: const Key('insight-day-streak'),
          child: Row(
            children: <Widget>[
              Icon(
                AppIcons.listChecks,
                size: 20,
                color: streak.isNew
                    ? AppColors.secondaryText(context)
                    : AppColors.credit(context),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  streak.labelAr,
                  style: const TextStyle(fontSize: 12.5, height: 1.6),
                ),
              ),
            ],
          ),
        ),
        if (streak.lastClosed != null)
          InsightNote(
            'آخر يوم مقفول: ${insightDateAr(streak.lastClosed!)}.',
            icon: AppIcons.clockCounterClockwise,
          ),
        const InsightSectionTitle('درجة صحة الفلوس'),
        _scoreCard(context, health),
      ],
    );
  }

  Widget _figure(BuildContext context, String label, double amount) {
    final Color color = amount < 0
        ? AppColors.debit(context)
        : AppColors.credit(context);
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              color: AppColors.secondaryText(context),
            ),
          ),
          const SizedBox(height: 2),
          MoneyText(
            formatMoney(amount, decimals: false),
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _scoreCard(BuildContext context, HealthScore health) {
    final Color muted = AppColors.secondaryText(context);
    return InsightCard(
      key: const Key('insight-health-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (health.hasScore) ...<Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Text(
                  '${health.score}',
                  key: const Key('insight-health-score'),
                  style: const TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 6, right: 4),
                  child: Text(
                    'من 100',
                    style: TextStyle(fontSize: 12, color: muted),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              health.readingAr,
              style: const TextStyle(fontSize: 12.5, height: 1.6),
            ),
          ] else
            InsightCard(
              padding: EdgeInsets.zero,
              child: Text(
                health.reasonAr ?? 'مفيش درجة لحد ما البيانات تكفي.',
                key: const Key('insight-health-reason'),
                style: TextStyle(fontSize: 12.5, height: 1.6, color: muted),
              ),
            ),
          const SizedBox(height: 12),
          Text(
            'سبب الدرجة',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: muted,
            ),
          ),
          const SizedBox(height: 8),
          for (final HealthAxis axis in health.axes)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          axis.labelAr,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      InsightChip(
                        text: axis.hasValue
                            ? '${axis.percent}%'
                            : 'ناقص بيانات',
                        color: axis.hasValue ? const Color(0xFF10B981) : muted,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  if (axis.hasValue) ...<Widget>[
                    InsightShareBar(
                      share: axis.value ?? 0,
                      color: const Color(0xFF10B981),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      axis.detailAr,
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.6,
                        color: muted,
                      ),
                    ),
                  ] else
                    Text(
                      axis.missingAr ?? '',
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.6,
                        color: muted,
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// كارت مختصر للرئيسية: النهارده، والسلسلة، والدرجة، ودوسة تفتح الشاشة.
class InsightDayCloseCard extends StatefulWidget {
  const InsightDayCloseCard({
    super.key,
    required this.load,
    required this.store,
    required this.onOpen,
  });

  final Future<InsightSnapshot> Function() load;
  final DayCloseStore store;
  final VoidCallback onOpen;

  @override
  State<InsightDayCloseCard> createState() => _InsightDayCloseCardState();
}

class _InsightDayCloseCardState extends State<InsightDayCloseCard> {
  late final Future<InsightSnapshot> _snapshot = widget.load();
  DayCloseBook? _book;

  @override
  void initState() {
    super.initState();
    widget.store.load().then((DayCloseBook book) {
      if (mounted) setState(() => _book = book);
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<InsightSnapshot>(
      future: _snapshot,
      builder: (BuildContext context, AsyncSnapshot<InsightSnapshot> async) {
        final InsightSnapshot? snapshot = async.data;
        final DayCloseBook book = _book ?? const DayCloseBook.empty();
        final bool ready = snapshot != null && _book != null;
        final DayStreak streak = snapshot == null
            ? const DayStreak(days: 0, todayClosed: false, lastClosed: null)
            : streakOf(book, snapshot.now);
        final HealthScore? health = snapshot == null
            ? null
            : moneyHealth(snapshot);
        return InkWell(
          key: const Key('insight-home-card'),
          borderRadius: BorderRadius.circular(20),
          onTap: widget.onOpen,
          child: InsightCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Icon(
                      AppIcons.gauge,
                      size: 18,
                      color: AppColors.secondaryText(context),
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'قفل اليوم وصحة الفلوس',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Icon(
                      AppIcons.caretLeft,
                      size: 16,
                      color: AppColors.secondaryText(context),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  !ready
                      ? 'بنقرا بياناتك…'
                      : '${streak.labelAr} '
                            '${health != null && health.hasScore ? 'درجتك ${health.score} من 100.' : ''}',
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.6,
                    color: AppColors.secondaryText(context),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
