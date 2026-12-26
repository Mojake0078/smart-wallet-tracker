// شاشة البند ٣٢: تقسيم فاتورة وتتبع مين دفع، ورسالة جاهزة بتتبعت بموافقة.
//
// التطبيق مابيتصلش بالإنترنت، فمفيش رابط على ويب. اللي بنعمله: تقسيم بالقرش
// بيجمع بالظبط على إجمالي الفاتورة، وتتبع مين دفع، ورسالة جاهزة فيها الإجمالي
// والأنصبة والمرجع.
//
// قاعدة مش بتتكسر: مفيش حاجة بتتبعت لوحدها. الرسالة بتتعرض بنصها بالظبط،
// والمستخدم لازم يوافق على النص ده بالظبط قبل ما زرار الشير يشتغل. لو النص أو
// المستلم اتغيّر، الموافقة بتقع.
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../../app_icons.dart';
import '../../digits.dart';
import '../../instalments.dart' show shortArabicDate;
import '../../money_format.dart';
import 'split_bill.dart';
import 'store.dart';
import 'ui.dart';

/// الشير الحقيقي: شيت المشاركة في النظام. المستخدم هو اللي بيختار اللي يبعته.
class SystemShareLauncher implements ShareLauncher {
  const SystemShareLauncher();

  @override
  Future<void> launch(PreparedShare share) async {
    await SharePlus.instance.share(
      ShareParams(text: share.text, subject: 'تقسيم فاتورة'),
    );
  }
}

class SplitBillPage extends StatefulWidget {
  const SplitBillPage({
    super.key,
    required this.repository,
    this.now,
    this.launcher = const SystemShareLauncher(),
  });

  final ObligationsRepository repository;
  final DateTime? now;

  /// بيدخل من الاختبار كنسخة مزيفة بتسجّل اللي كان هيتشير.
  final ShareLauncher launcher;

  @override
  State<SplitBillPage> createState() => _SplitBillPageState();
}

class _SplitBillPageState extends State<SplitBillPage> {
  bool _loading = true;
  List<BillSplit> _splits = <BillSplit>[];

  DateTime get _now => widget.now ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final List<BillSplit> items = await widget.repository.loadSplits();
    if (!mounted) return;
    setState(() {
      _splits = items;
      _loading = false;
    });
  }

  Future<void> _create() async {
    final BillSplit? draft = await showOraSheet<BillSplit>(
      context,
      builder: (BuildContext sheetContext) => _SplitSheet(now: _now),
    );
    if (draft == null) return;
    await widget.repository.saveSplit(draft);
    await _load();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('الفاتورة اتقسمت.')));
  }

  Future<void> _togglePaid(BillSplit split, SplitShare share) async {
    await widget.repository.setSplitSharePaid(
      splitId: split.id,
      person: share.person,
      paid: !share.paid,
      at: _now,
    );
    await _load();
  }

  Future<void> _share(BillSplit split) async {
    final _ShareResult? result = await showOraSheet<_ShareResult>(
      context,
      builder: (BuildContext sheetContext) =>
          _ShareSheet(split: split, launcher: widget.launcher),
    );
    if (result == null) return;
    if (result.outcome == ShareOutcome.launched) {
      await widget.repository.markSplitShared(
        splitId: split.id,
        recipient: result.recipient,
        at: _now,
      );
      await _load();
    }
    if (!mounted) return;
    final String message = switch (result.outcome) {
      ShareOutcome.launched =>
        'الرسالة اتفتحت في شيت المشاركة — انت اللي بتختار اللي تبعتها له.',
      ShareOutcome.needsApproval => 'لازم توافق على النص ده بالظبط قبل الشير.',
      ShareOutcome.failed => 'النظام رفض يفتح شيت المشاركة.',
    };
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return OraScreen(
      title: 'تقسيم فاتورة',
      floatingAction: FloatingActionButton.extended(
        key: const Key('split-add'),
        elevation: 0,
        onPressed: _loading ? null : _create,
        icon: const Icon(AppIcons.fileText, size: 18),
        label: const Text('فاتورة جديدة'),
      ),
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 90),
                children: <Widget>[
                  const OraNote(
                    'مفيش رابط على ويب: التطبيق مابيتصلش بالإنترنت. الرسالة '
                    'فيها المرجع والأنصبة، وبتتبعت من شيت النظام بعد ما توافق '
                    'على نصها.',
                  ),
                  const SizedBox(height: 14),
                  if (_splits.isEmpty)
                    const OraEmptyState(
                      icon: AppIcons.fileText,
                      title: 'مفيش فواتير مقسومة',
                      subtitle:
                          'اقسم فاتورة على أشخاص، وعلّم مين دفع، '
                          'وجهّز رسالة تبعتها لما توافق على نصها.',
                    )
                  else
                    for (final BillSplit split in _splits) ...<Widget>[
                      _splitCard(split),
                      const SizedBox(height: 10),
                    ],
                ],
              ),
            ),
    );
  }

  Widget _splitCard(BillSplit split) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    final SplitTotals totals = splitTotals(split);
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
                      split.title,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'دفعها ${split.payer} · '
                      '${shortArabicDate(split.createdAt)} · ${split.reference}',
                      style: TextStyle(
                        fontSize: 11,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              OraMoney(split.total, size: 15, color: colors.primary),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              OraPill(
                '${totals.paidCount} من ${totals.peopleCount} دفعوا',
                color: totals.outstanding <= 0
                    ? colors.primary
                    : colors.onSurfaceVariant,
                icon: AppIcons.checkCircle,
              ),
              const Spacer(),
              Text(
                'لسه ${formatMoney(totals.outstanding)}',
                style: TextStyle(fontSize: 11.5, color: colors.error),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (final SplitShare share in split.shares)
            InkWell(
              key: Key('split-paid-${split.id}-${share.person}'),
              borderRadius: BorderRadius.circular(10),
              onTap: () => _togglePaid(split, share),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: <Widget>[
                    Icon(
                      share.paid
                          ? AppIcons.checkCircle
                          : AppIcons.clockCounterClockwise,
                      size: 16,
                      color: share.paid
                          ? colors.primary
                          : colors.onSurfaceVariant,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        share.person,
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                    OraMoney(share.amount, size: 13),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 4),
          Row(
            children: <Widget>[
              TextButton.icon(
                key: Key('split-share-${split.id}'),
                onPressed: () => _share(split),
                icon: const Icon(AppIcons.export, size: 16),
                label: const Text('جهّز رسالة'),
              ),
              const Spacer(),
              if (split.sharedAt != null)
                Text(
                  'اتبعتت لـ ${split.sharedWith ?? ''} · '
                  '${shortArabicDate(split.sharedAt!)}',
                  style: TextStyle(
                    fontSize: 10.5,
                    color: colors.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// شيت تقسيم فاتورة جديدة: أسماء، وقسمة متساوية بالقرش.
class _SplitSheet extends StatefulWidget {
  const _SplitSheet({required this.now});

  final DateTime now;

  @override
  State<_SplitSheet> createState() => _SplitSheetState();
}

class _SplitSheetState extends State<_SplitSheet> {
  final TextEditingController _title = TextEditingController();
  final TextEditingController _total = TextEditingController();
  final TextEditingController _payer = TextEditingController();
  final List<TextEditingController> _people = <TextEditingController>[
    TextEditingController(),
    TextEditingController(),
    TextEditingController(),
  ];
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _total.dispose();
    _payer.dispose();
    for (final TextEditingController controller in _people) {
      controller.dispose();
    }
    super.dispose();
  }

  void _save() {
    final double? total = double.tryParse(normalizeDigits(_total.text).trim());
    final List<String> names = <String>[
      for (final TextEditingController controller in _people)
        if (controller.text.trim().isNotEmpty) controller.text.trim(),
    ];
    final double amount = total ?? 0;
    final List<double> amounts = splitAmounts(amount, names.length);
    final BillSplit draft = BillSplit(
      id: 0,
      title: _title.text.trim(),
      total: amount,
      payer: _payer.text.trim(),
      // المرجع أرقام بس: شاشة عربية مافهاش حروف لاتينية.
      reference: '${widget.now.millisecondsSinceEpoch % 100000}',
      createdAt: widget.now,
      shares: <SplitShare>[
        for (int i = 0; i < names.length; i++)
          SplitShare(person: names[i], amount: amounts[i]),
      ],
    );
    final List<String> problems = splitProblems(draft);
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
              'فاتورة جديدة',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            OraField(controller: _title, label: 'اسم الفاتورة'),
            OraField(
              controller: _total,
              label: 'الإجمالي',
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              prefix: 'ج.م ',
            ),
            OraField(controller: _payer, label: 'مين دفع'),
            const OraSectionTitle('الأشخاص — القسمة متساوية بالقرش'),
            for (int i = 0; i < _people.length; i++)
              OraField(controller: _people[i], label: 'شخص ${i + 1}'),
            TextButton.icon(
              key: const Key('split-add-person'),
              onPressed: () =>
                  setState(() => _people.add(TextEditingController())),
              icon: const Icon(AppIcons.usersThree, size: 16),
              label: const Text('زوّد شخص'),
            ),
            if (_error != null) ...<Widget>[
              Text(
                _error!,
                style: TextStyle(color: colors.error, fontSize: 12),
              ),
              const SizedBox(height: 8),
            ],
            OraPrimaryButton(label: 'اقسم', onPressed: _save),
          ],
        ),
      ),
    );
  }
}

class _ShareResult {
  const _ShareResult({required this.outcome, required this.recipient});

  final ShareOutcome outcome;
  final String recipient;
}

/// شيت الرسالة الجاهزة: النص بالظبط، والمستلم، والموافقة، وبعدها الشير.
class _ShareSheet extends StatefulWidget {
  const _ShareSheet({required this.split, required this.launcher});

  final BillSplit split;
  final ShareLauncher launcher;

  @override
  State<_ShareSheet> createState() => _ShareSheetState();
}

class _ShareSheetState extends State<_ShareSheet> {
  final TextEditingController _recipient = TextEditingController();
  final ShareGate _gate = ShareGate();
  bool _approved = false;
  String? _error;

  PreparedShare get _prepared =>
      prepareSplitShare(widget.split, _recipient.text);

  @override
  void dispose() {
    _recipient.dispose();
    super.dispose();
  }

  void _approve(bool value) {
    setState(() {
      _approved = value;
      if (value) {
        _gate.approve(_prepared);
      } else {
        _gate.revoke();
      }
      _error = null;
    });
  }

  Future<void> _share() async {
    if (_recipient.text.trim().isEmpty) {
      setState(() => _error = 'اكتب اسم اللي الرسالة رايحة له.');
      return;
    }
    if (!_approved) {
      setState(() => _error = 'لازم توافق على النص ده بالظبط قبل الشير.');
      return;
    }
    final ShareOutcome outcome = await sharePrepared(
      gate: _gate,
      share: _prepared,
      launcher: widget.launcher,
    );
    if (!mounted) return;
    if (outcome == ShareOutcome.needsApproval) {
      setState(
        () => _error = 'النص اتغيّر بعد الموافقة. راجع النص ووافق تاني.',
      );
      return;
    }
    Navigator.of(context)
        .pop(_ShareResult(outcome: outcome, recipient: _recipient.text.trim()));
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
              'رسالة جاهزة',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            OraField(
              controller: _recipient,
              label: 'الرسالة رايحة لمين',
              // أي تغيير في المستلم بيلغي الموافقة: الموافقة على نص ومستلم
              // معيّنين، مش على الفكرة.
              onChanged: (_) => setState(() {
                _approved = false;
                _gate.revoke();
                _error = null;
              }),
            ),
            OraCard(
              color: colors.surfaceContainerHighest,
              child: Text(
                _prepared.text,
                key: const Key('split-share-preview'),
                style: const TextStyle(fontSize: 12.5, height: 1.6),
              ),
            ),
            const SizedBox(height: 10),
            const OraNote(
              'التطبيق مابيبعتش لوحده. الشير بيفتح شيت النظام وانت اللي '
              'بتختار اللي تبعتها له.',
            ),
            SwitchListTile(
              key: const Key('split-share-approve'),
              contentPadding: EdgeInsets.zero,
              value: _approved,
              onChanged: _approve,
              title: const Text('موافق على النص ده بالظبط'),
            ),
            if (_error != null) ...<Widget>[
              Text(
                _error!,
                style: TextStyle(color: colors.error, fontSize: 12),
              ),
              const SizedBox(height: 8),
            ],
            OraPrimaryButton(
              label: 'شارك',
              icon: AppIcons.export,
              onPressed: _approved ? _share : null,
            ),
          ],
        ),
      ),
    );
  }
}
