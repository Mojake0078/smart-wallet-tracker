/// شاشة جرد الحساب: تسجّل صورة بتاريخ لكل حساب، وتوريك الفرق، وتفكّرك.
///
/// القاعدة اللي الشاشة بتلتزم بيها: الفرق بيتقال ومابيتقفلش. مفيش زر
/// «طابق الرصيد» ومفيش تعديل تلقائي — الجرد بيسجّل، والمستخدم هو اللي يعمل
/// حاجة في البنك أو في التطبيق.
library;

import 'package:flutter/material.dart';

import '../../app_colors.dart';
import '../../app_icons.dart';
import '../../digits.dart' show normalizeDigits;
import '../../main.dart' show DatabaseService;
import '../data/data_source.dart';
import '../data/labels.dart';
import '../data/period.dart' show oraDateAr;
import '../data/recon.dart';
import '../data/recon_notifier.dart';

/// مخزن المفاتيح من قاعدة التطبيق، من غير أي تعديل على الجدول.
class DatabaseOraMetaStore implements OraMetaStore {
  DatabaseOraMetaStore([DatabaseService? db])
    : _db = db ?? DatabaseService.instance;

  final DatabaseService _db;

  @override
  Future<String?> readMeta(String key) => _db.readMeta(key);

  @override
  Future<void> writeMeta(String key, String value) => _db.writeMeta(key, value);
}

class OraReconPage extends StatefulWidget {
  const OraReconPage({
    super.key,
    this.load,
    this.store,
    this.now,
    this.notifier,
    this.useNotifications = true,
  });

  final Future<OraData> Function()? load;

  /// دفتر الجرد. الافتراضي محفوظ في `app_meta` جوه قاعدة التطبيق.
  final OraReconStore? store;
  final DateTime? now;

  /// تذكير النظام. الاختبار بيمرّر نسخة فاضية عشان مايتفتحش قناة أندرويد.
  final OraReconNotifier? notifier;
  final bool useNotifications;

  @override
  State<OraReconPage> createState() => _OraReconPageState();
}

class _OraReconPageState extends State<OraReconPage> {
  late final DateTime _now;
  late final OraReconStore _store;
  OraData _data = const OraData.empty();
  OraReconJournal _journal = const OraReconJournal();
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _now = widget.now ?? DateTime.now();
    _store = widget.store ?? OraReconStore(DatabaseOraMetaStore());
    _load();
  }

  Future<void> _load() async {
    final Future<OraData> Function() loader = widget.load ?? loadOraData;
    try {
      final List<Object> both = await Future.wait(<Future<Object>>[
        loader(),
        _store.load(),
      ]);
      if (!mounted) return;
      setState(() {
        _data = both[0] as OraData;
        _journal = both[1] as OraReconJournal;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _loading = false);
      _snack('تعذّر تحميل الحسابات. جرّب تفتح الشاشة تاني.');
    }
  }

  List<Map<String, dynamic>> get _openAccounts => <Map<String, dynamic>>[
    for (final Map<String, dynamic> account in _data.accounts)
      if (account['closed_at'] == null) account,
  ];

  Future<void> _setCadence(OraReconCadence cadence) async {
    final OraReconJournal next = await _store.setCadence(cadence);
    if (!mounted) return;
    setState(() => _journal = next);
    if (widget.useNotifications) {
      if (cadence == OraReconCadence.off) {
        await (widget.notifier ?? oraReconNotifier).cancel();
      } else {
        final OraReconNotifier notifier = widget.notifier ?? oraReconNotifier;
        final OraReconReminderResult permission = await notifier
            .ensurePermission();
        if (permission == OraReconReminderResult.granted) {
          await syncOraReconReminder(next, now: _now, notifier: notifier);
        } else if (mounted) {
          _snack(
            permission == OraReconReminderResult.permanentlyDenied
                ? 'الإشعارات مقفولة من إعدادات النظام، فالتذكير مش هيوصل. الجرد '
                      'نفسه شغال.'
                : 'من غير إذن الإشعارات مفيش تذكير، لكن الجرد شغال.',
          );
        }
      }
    }
    if (mounted) _snack('التذكير: ${cadence.labelAr}');
  }

  Future<void> _runRecon(Map<String, dynamic> account) async {
    final TextEditingController balance = TextEditingController();
    final TextEditingController note = TextEditingController();
    final double appBalance = (account['balance'] as num?)?.toDouble() ?? 0;

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          key: const Key('ora-recon-dialog'),
          title: Text('جرد ${oraAccountLabel(account)}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'رصيد التطبيق دلوقتي: ${oraMoney(appBalance)}',
                key: const Key('ora-recon-app-balance'),
                style: const TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 10),
              TextField(
                key: const Key('ora-recon-statement'),
                controller: balance,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'رصيد كشف الحساب أو تطبيق البنك',
                  hintText: 'سيبه فاضي لو مش عايز تقارن دلوقتي',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                key: const Key('ora-recon-note'),
                controller: note,
                decoration: const InputDecoration(
                  labelText: 'ملاحظة (اختياري)',
                  hintText: 'مثال: فرق رسوم البنك',
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'الجرد بيسجّل الرقم بس. لو في فرق، التطبيق مش هيعدّل رصيد '
                'الحساب ولا هيدّعي إنه عرف السبب.',
                style: TextStyle(fontSize: 11),
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              key: const Key('ora-recon-cancel'),
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              key: const Key('ora-recon-confirm'),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('سجّل'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true) return;

    final String rawBalance = normalizeDigits(balance.text)
        .replaceAll(',', '')
        .trim();
    final double? statement = rawBalance.isEmpty
        ? null
        : double.tryParse(rawBalance);
    if (rawBalance.isNotEmpty && statement == null) {
      _snack('الرقم اللي كتبته مش مفهوم. اكتبه أرقام بس.');
      return;
    }

    final OraReconEntry entry = buildOraReconEntry(
      account: account,
      transactions: _data.transactions,
      at: _now,
      statementBalance: statement,
      note: note.text,
    );
    final OraReconJournal next = await _store.add(entry);
    if (!mounted) return;
    setState(() => _journal = next);
    if (widget.useNotifications) {
      await syncOraReconReminder(next, now: _now, notifier: widget.notifier);
    }
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          key: const Key('ora-recon-result'),
          title: Text(switch (entry.verdict) {
            OraReconVerdict.matched => 'الرصيدين متفقين',
            OraReconVerdict.difference => 'في فرق مسجّل',
            OraReconVerdict.unknown => 'اتسجّل رصيد التطبيق',
          }),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              for (final String unknown in entry.unknowns)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    '• $unknown',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('تمام'),
            ),
          ],
        ),
      ),
    );
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('جرد الحساب')),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                children: <Widget>[
                  _dueCard(context),
                  const SizedBox(height: 12),
                  _cadenceCard(context),
                  const SizedBox(height: 12),
                  _accountsCard(context),
                  const SizedBox(height: 12),
                  _historyCard(context),
                ],
              ),
      ),
    );
  }

  Widget _dueCard(BuildContext context) {
    final Color muted = AppColors.secondaryText(context);
    final bool due = _journal.isDue(_now);
    final int? days = _journal.daysSinceLast(_now);
    return _card(context, <Widget>[
      Row(
        children: <Widget>[
          Icon(
            due ? AppIcons.bellRinging : AppIcons.checkCircle,
            size: 18,
            color: due ? Theme.of(context).colorScheme.primary : muted,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              due
                  ? (days == null
                        ? 'لسه مفيش جرد مسجّل'
                        : 'الجرد مستحق: فات ${oraDaysLabel(days)} من آخر جرد')
                  : (days == null
                        ? 'مفيش جرد مسجّل'
                        : 'آخر جرد كان قبل ${oraDaysLabel(days)}'),
              key: const Key('ora-recon-due'),
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
      const SizedBox(height: 6),
      Text(
        'الجرد معناه: تفتح تطبيق البنك، تشوف الرصيد، وتكتبه هنا. التطبيق يقارنه '
        'باللي عنده ويسجّل الفرق بتاريخه.',
        style: TextStyle(fontSize: 11, color: muted),
      ),
    ]);
  }

  Widget _cadenceCard(BuildContext context) {
    return _card(context, <Widget>[
      const Text(
        'التذكير',
        style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
      ),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        children: <Widget>[
          for (final OraReconCadence cadence in OraReconCadence.values)
            ChoiceChip(
              key: Key('ora-recon-cadence-${cadence.name}'),
              label: Text(cadence.labelAr),
              selected: _journal.cadence == cadence,
              onSelected: (_) => _setCadence(cadence),
            ),
        ],
      ),
    ]);
  }

  Widget _accountsCard(BuildContext context) {
    final Color muted = AppColors.secondaryText(context);
    final List<Map<String, dynamic>> accounts = _openAccounts;
    return _card(context, <Widget>[
      const Text(
        'الحسابات',
        style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
      ),
      const SizedBox(height: 4),
      if (accounts.isEmpty)
        Text(
          'مفيش حسابات مفتوحة. ضيف حساب من الرئيسية الأول.',
          style: TextStyle(fontSize: 12, color: muted),
        ),
      for (final Map<String, dynamic> account in accounts) ...<Widget>[
        const Divider(height: 20),
        Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    oraAccountLabel(account),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'رصيد التطبيق ${oraMoney((account['balance'] as num?)?.toDouble() ?? 0)}'
                    '${_lastReconText(account)}',
                    style: TextStyle(fontSize: 11, color: muted),
                  ),
                ],
              ),
            ),
            TextButton(
              key: Key('ora-recon-run-${account['id']}'),
              onPressed: () => _runRecon(account),
              child: const Text('سجّل جرد'),
            ),
          ],
        ),
      ],
    ]);
  }

  String _lastReconText(Map<String, dynamic> account) {
    final Object? id = account['id'];
    if (id is! num) return '';
    final OraReconEntry? entry = _journal.lastForAccount(id.toInt());
    if (entry == null) return ' • مفيش جرد لسه';
    return ' • آخر جرد ${oraDateAr(entry.at)}';
  }

  Widget _historyCard(BuildContext context) {
    final Color muted = AppColors.secondaryText(context);
    final List<OraReconEntry> entries = _journal.entries.take(20).toList();
    return _card(context, <Widget>[
      const Text(
        'سجل الجرد',
        style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
      ),
      const SizedBox(height: 4),
      if (entries.isEmpty)
        Text(
          'مفيش صور محفوظة. أول جرد هيتسجّل هنا بتاريخه.',
          key: const Key('ora-recon-empty'),
          style: TextStyle(fontSize: 12, color: muted),
        ),
      for (final OraReconEntry entry in entries)
        // الكارت ده Container بلون، وExpansionTile بيرسم خلفيته وحبره على أقرب
        // Material. المادة الشفافة هنا بتخلي الرسم يطلع على لون الكارت بدل ما
        // يتغطى.
        Material(
          type: MaterialType.transparency,
          child: ExpansionTile(
            key: Key('ora-recon-entry-${entry.id}'),
            tilePadding: EdgeInsets.zero,
            // سهم الفتح من عيلة أيقونات التطبيق، مش أيقونة ماتيريال: الشاشة
            // كلها بترسم بعيلة واحدة.
            trailing: const Icon(AppIcons.caretDown, size: 16),
            childrenPadding: const EdgeInsets.only(bottom: 8),
            title: Text(
              entry.accountLabel,
              style: const TextStyle(fontSize: 13),
            ),
            subtitle: Text(
              '${oraDateAr(entry.at)} • ${entry.summaryAr}',
              style: TextStyle(fontSize: 11, color: muted),
            ),
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      'رصيد التطبيق: ${oraMoney(entry.appBalance)}',
                      style: const TextStyle(fontSize: 11),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      entry.statementBalance == null
                          ? 'كشف الحساب: مكتوبش'
                          : 'كشف الحساب: ${oraMoney(entry.statementBalance!)}',
                      style: const TextStyle(fontSize: 11),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              for (final String unknown in entry.unknowns)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    '• $unknown',
                    style: TextStyle(fontSize: 11, color: muted),
                  ),
                ),
              if (entry.note != null && entry.note!.trim().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    'ملاحظتك: ${entry.note!.trim()}',
                    style: const TextStyle(fontSize: 11),
                  ),
                ),
            ],
          ),
        ),
    ]);
  }

  Widget _card(BuildContext context, List<Widget> children) => Container(
    padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
    decoration: BoxDecoration(
      color: Theme.of(context).cardColor,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(
        color: AppColors.secondaryText(context).withValues(alpha: 0.18),
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    ),
  );
}
