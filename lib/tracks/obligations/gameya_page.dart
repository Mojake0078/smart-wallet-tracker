// شاشة البند ٣٠: الجمعية بأدوار ومدير وقبض مربوط بالتقويم.
//
// كل جمعية كارت: قيمة القبض، والأسهم، والدور الجاي بالتاريخ، وكل الأدوار
// وحالتها. المدير هو اللي بيوقف الجمعية، والإيقاف بيمنع القبض اللي بعده.
import 'package:flutter/material.dart';

import '../../app_icons.dart';
import '../../digits.dart';
import '../../instalments.dart' show shortArabicDate;
import 'gameya.dart';
import 'store.dart';
import 'ui.dart';

class GameyaPage extends StatefulWidget {
  const GameyaPage({super.key, required this.repository, this.now});

  final ObligationsRepository repository;
  final DateTime? now;

  @override
  State<GameyaPage> createState() => _GameyaPageState();
}

class _GameyaPageState extends State<GameyaPage> {
  bool _loading = true;
  List<Gameya> _gameyas = <Gameya>[];

  DateTime get _now => widget.now ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final List<Gameya> items = await widget.repository.loadGameyas();
    if (!mounted) return;
    setState(() {
      _gameyas = items;
      _loading = false;
    });
  }

  Future<void> _create() async {
    final Gameya? draft = await showOraSheet<Gameya>(
      context,
      builder: (BuildContext sheetContext) => _GameyaSheet(now: _now),
    );
    if (draft == null) return;
    await widget.repository.saveGameya(draft);
    await _load();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('الجمعية اتسجلت.')));
  }

  Future<void> _stop(Gameya gameya) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: const Text('أوقف الجمعية؟'),
        content: Text(
          'بعد الإيقاف مفيش قبض هيحصل لأي دور جاي في «${gameya.name}». '
          'اللي قبض قبل كده بيفضل زي ما هو.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('رجوع'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('أوقف'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await widget.repository.stopGameya(gameya.id, _now);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return OraScreen(
      title: 'الجمعية',
      floatingAction: FloatingActionButton.extended(
        key: const Key('gameya-add'),
        elevation: 0,
        onPressed: _loading ? null : _create,
        icon: const Icon(AppIcons.usersThree, size: 18),
        label: const Text('جمعية جديدة'),
      ),
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 90),
                children: <Widget>[
                  const OraNote(
                    'كل سهم له دور في شهر. قيمة القبض = مبلغ السهم × كل '
                    'الأسهم، وبتتكرر بعدد الأسهم.',
                  ),
                  const SizedBox(height: 14),
                  if (_gameyas.isEmpty)
                    const OraEmptyState(
                      icon: AppIcons.usersThree,
                      title: 'مفيش جمعيات',
                      subtitle:
                          'اعمل جمعية بأسهم، وحدّد الأدوار والشهور، '
                          'والتطبيق هيقولك مين بيقبض الشهر الجاي.',
                    )
                  else
                    for (final Gameya gameya in _gameyas) ...<Widget>[
                      _gameyaCard(gameya),
                      const SizedBox(height: 10),
                    ],
                ],
              ),
            ),
    );
  }

  Widget _gameyaCard(Gameya gameya) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    final List<GameyaTurn> turns = gameyaTurns(gameya, _now);
    final GameyaSummary summary = gameyaSummary(gameya, _now);
    final GameyaState state = gameyaState(gameya, _now);
    final Color stateColor = switch (state) {
      GameyaState.running => colors.primary,
      GameyaState.finished => colors.onSurfaceVariant,
      GameyaState.stopped => colors.error,
    };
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
                      gameya.name,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'المدير: ${gameya.adminName} · '
                      '${summary.collectedTurns} من ${summary.totalTurns} دور قبضوا',
                      style: TextStyle(
                        fontSize: 11,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              OraPill(gameyaStateLabel(gameya, _now), color: stateColor),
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
                      'قيمة القبض',
                      style: TextStyle(
                        fontSize: 11,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    OraMoney(summary.pot, size: 15, color: colors.primary),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'السهم في الشهر',
                      style: TextStyle(
                        fontSize: 11,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    OraMoney(gameya.shareAmount, size: 13),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'الأسهم',
                      style: TextStyle(
                        fontSize: 11,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    Text(
                      '${gameya.totalShares}',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          OraNote(
            gameyaNextPayoutLabel(gameya, _now),
            icon: AppIcons.calendarDots,
          ),
          const SizedBox(height: 10),
          const OraSectionTitle('الأدوار'),
          for (final GameyaTurn turn in turns.take(6)) ...<Widget>[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: <Widget>[
                  Text(
                    '${turn.index}.',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      turn.memberName,
                      style: const TextStyle(fontSize: 12.5),
                    ),
                  ),
                  Text(
                    shortArabicDate(turn.date),
                    style: TextStyle(
                      fontSize: 11,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (turn.collected)
                    OraPill('قبض', color: colors.primary)
                  else
                    OraPill('جاي', color: colors.onSurfaceVariant),
                ],
              ),
            ),
          ],
          if (turns.length > 6)
            Text(
              'و${turns.length - 6} دور كمان',
              style: TextStyle(fontSize: 11, color: colors.onSurfaceVariant),
            ),
          if (!gameya.stopped) ...<Widget>[
            const SizedBox(height: 6),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                key: Key('gameya-stop-${gameya.id}'),
                onPressed: () => _stop(gameya),
                icon: Icon(AppIcons.x, size: 16, color: colors.error),
                label: Text(
                  'أوقف الجمعية',
                  style: TextStyle(color: colors.error),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// شيت إنشاء جمعية.
class _GameyaSheet extends StatefulWidget {
  const _GameyaSheet({required this.now});

  final DateTime now;

  @override
  State<_GameyaSheet> createState() => _GameyaSheetState();
}

class _GameyaSheetState extends State<_GameyaSheet> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _share = TextEditingController();
  final TextEditingController _day = TextEditingController(text: '1');
  final TextEditingController _admin = TextEditingController();
  final List<_MemberRow> _members = <_MemberRow>[
    _MemberRow(),
    _MemberRow(),
    _MemberRow(),
  ];
  late DateTime _startMonth = DateTime(widget.now.year, widget.now.month);
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _share.dispose();
    _day.dispose();
    _admin.dispose();
    for (final _MemberRow row in _members) {
      row.dispose();
    }
    super.dispose();
  }

  void _save() {
    final double? share = double.tryParse(normalizeDigits(_share.text).trim());
    final int? day = int.tryParse(normalizeDigits(_day.text).trim());
    final List<GameyaMember> members = <GameyaMember>[
      for (final _MemberRow row in _members)
        if (row.name.text.trim().isNotEmpty)
          GameyaMember(
            name: row.name.text.trim(),
            shares: int.tryParse(normalizeDigits(row.shares.text).trim()) ?? 1,
          ),
    ];
    final Gameya draft = Gameya(
      id: 0,
      name: _name.text.trim(),
      shareAmount: share ?? 0,
      monthlyDay: day ?? 0,
      startMonth: _startMonth,
      members: members,
      adminName: _admin.text.trim(),
      createdAt: widget.now,
    );
    final List<String> problems = gameyaProblems(draft);
    if (problems.isNotEmpty) {
      setState(() => _error = problems.first);
      return;
    }
    Navigator.of(context).pop(draft);
  }

  Future<void> _pickMonth() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _startMonth,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      helpText: 'أول شهر في الجمعية',
    );
    if (picked == null) return;
    setState(() => _startMonth = DateTime(picked.year, picked.month));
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
              'جمعية جديدة',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            OraField(controller: _name, label: 'اسم الجمعية'),
            Row(
              children: <Widget>[
                Expanded(
                  child: OraField(
                    controller: _share,
                    label: 'مبلغ السهم',
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    prefix: 'ج.م ',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OraField(
                    controller: _day,
                    label: 'يوم القبض',
                    keyboardType: TextInputType.number,
                    hint: '1…31',
                  ),
                ),
              ],
            ),
            OraField(controller: _admin, label: 'اللي بيدير الجمعية'),
            Row(
              children: <Widget>[
                const Expanded(
                  child: Text('أول شهر', style: TextStyle(fontSize: 13)),
                ),
                TextButton.icon(
                  key: const Key('gameya-start-month'),
                  onPressed: _pickMonth,
                  icon: const Icon(AppIcons.calendarDots, size: 16),
                  label: Text('${_startMonth.month} / ${_startMonth.year}'),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const OraSectionTitle('الأعضاء والأسهم'),
            for (int i = 0; i < _members.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: OraField(
                        controller: _members[i].name,
                        label: 'عضو ${i + 1}',
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 84,
                      child: OraField(
                        controller: _members[i].shares,
                        label: 'أسهم',
                        keyboardType: TextInputType.number,
                      ),
                    ),
                  ],
                ),
              ),
            TextButton.icon(
              key: const Key('gameya-add-member'),
              onPressed: () => setState(() => _members.add(_MemberRow())),
              icon: const Icon(AppIcons.usersThree, size: 16),
              label: const Text('زوّد عضو'),
            ),
            if (_error != null) ...<Widget>[
              Text(
                _error!,
                style: TextStyle(color: colors.error, fontSize: 12),
              ),
              const SizedBox(height: 8),
            ],
            OraPrimaryButton(label: 'احفظ الجمعية', onPressed: _save),
          ],
        ),
      ),
    );
  }
}

class _MemberRow {
  final TextEditingController name = TextEditingController();
  final TextEditingController shares = TextEditingController(text: '1');

  void dispose() {
    name.dispose();
    shares.dispose();
  }
}
