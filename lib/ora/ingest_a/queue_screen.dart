// شاشة الإدخالات المنتظرة: اللي اتسجل والشبكة مش موجودة، وكام يوم باقي له.
//
// الشاشة بتقول القاعدة صريحة (٧ أيام)، وبتوري كل إدخال وعمره، وبتزامن بزرار
// واحد. اللي بيتشال بسبب القاعدة بيظهر في نفس الشاشة كسبب، مش بيختفي بسكوت.
library;

import 'package:flutter/material.dart';

import '../../app_colors.dart';
import '../../app_icons.dart';
import '../../categories.dart';
import '../../money_format.dart';
import 'ingest_a_ui.dart';
import 'ledger_writer.dart';
import 'offline_queue.dart';
import 'queue_location.dart';

class OraQueueScreen extends StatefulWidget {
  const OraQueueScreen({super.key, this.queue, this.ledger, this.now});

  final OfflineEntryQueue? queue;
  final OraLedger? ledger;
  final DateTime Function()? now;

  @override
  State<OraQueueScreen> createState() => _OraQueueScreenState();
}

class _OraQueueScreenState extends State<OraQueueScreen> {
  List<QueuedEntry> _entries = const <QueuedEntry>[];
  bool _loading = true;
  bool _syncing = false;
  QueueSyncReport? _report;

  DateTime get _now => (widget.now ?? DateTime.now)();

  OfflineEntryQueue get _queue =>
      widget.queue ??
      OfflineEntryQueue(
        directory: oraQueueDirectory,
        now: widget.now ?? DateTime.now,
      );

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final List<QueuedEntry> entries = await _queue.pending();
    if (!mounted) return;
    setState(() {
      _entries = entries;
      _loading = false;
    });
  }

  Future<void> _sync() async {
    setState(() => _syncing = true);
    final QueueSyncReport report = await syncQueuedEntries(
      queue: _queue,
      ledger: widget.ledger ?? const DatabaseLedger(),
    );
    if (!mounted) return;
    setState(() {
      _report = report;
      _syncing = false;
    });
    await _load();
  }

  String _sourceLabel(Object? source) => switch ('$source') {
        'paste' => 'من رسالة بنك',
        'csv' => 'من كشف حساب',
        _ => 'إدخال بإيدك',
      };

  String _dateText(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final String rule = 'الإدخالات اللي بتتحفظ والشبكة مش موجودة بتفضل هنا لحد ما '
        'تتزامن، وبتتشال بعد ${kQueuedEntryLifetime.inDays} أيام من غير مزامنة.';
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('الإدخالات المنتظرة'), centerTitle: true),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: <Widget>[
            OraReasonBox(rule),
            if (_report != null) ...<Widget>[
              const SizedBox(height: 8),
              OraReasonBox(_reportText(_report!)),
            ],
            OraSectionTitle('في الطابور'),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_entries.isEmpty)
              OraCard(
                child: Text(
                  'مفيش إدخالات منتظرة. كل حاجة اتسجلت.',
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.secondaryText(context),
                  ),
                ),
              )
            else
              for (final QueuedEntry entry in _entries) _entryCard(context, entry),
            const SizedBox(height: 16),
            SizedBox(
              height: 48,
              child: FilledButton.icon(
                key: const Key('ora-queue-sync'),
                onPressed: _syncing || _entries.isEmpty ? null : _sync,
                icon: _syncing
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(AppIcons.arrowsClockwise, size: 18),
                label: Text(_syncing ? 'بيزامن...' : 'زامِن دلوقتي'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _reportText(QueueSyncReport report) {
    final List<String> parts = <String>[
      if (report.saved > 0) 'اتسجل ${report.saved}',
      if (report.duplicates > 0) '${report.duplicates} كانوا متسجلين قبل كده',
      if (report.failed > 0) '${report.failed} ما اتسجلوش وفضلوا في الطابور',
      if (report.purged > 0)
        '${report.purged} اتشالوا لأنهم عدّوا ${kQueuedEntryLifetime.inDays} أيام من غير مزامنة',
    ];
    if (parts.isEmpty) return 'مفيش حاجة اتزامنت.';
    return '${parts.join('، ')}.';
  }

  Widget _entryCard(BuildContext context, QueuedEntry entry) {
    final LedgerEntry? draft = LedgerEntry.fromJson(entry.draft);
    final int days = entry.remainingDays(_now);
    final String title = draft?.title ?? 'إدخال';
    final String amount =
        draft == null ? '' : formatMoney(draft.amount);
    final String category = draft == null
        ? ''
        : categoryById(draft.categoryId).label;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: OraCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                ),
                MoneyText(
                  amount,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: draft?.type == 'credit'
                        ? AppColors.credit(context)
                        : AppColors.debit(context),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '${_sourceLabel(entry.draft['source'])} · $category · ${_dateText(entry.capturedAt)}',
              style: TextStyle(
                fontSize: 11,
                color: AppColors.secondaryText(context),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              days == 1
                  ? 'باقي يوم واحد قبل ما يتشال'
                  : 'باقي $days أيام قبل ما يتشال',
              style: TextStyle(
                fontSize: 11,
                color: AppColors.secondaryText(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
