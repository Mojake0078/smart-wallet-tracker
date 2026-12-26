// شاشة «قايمة الكلمات».
//
// دي الشاشة اللي بيشوف فيها الكلمات اللي بتقرر: الرسالة دي حركة مالية ولا لأ،
// ومصروف ولا دخل، وتروح على أي حساب. الكلمات الجاهزة هي اللي التطبيق شغال
// بيها النهاردة، ومكتوبة هنا بالحرف عشان تبقى قابلة للمراجعة بدل ما تكون جوه
// كود المحلّل.
//
// الشاشة بتقرا القايمة من فوق لتحت: كلمة بتقول دخل، كلمة بتقول مصروف، كلمة
// بتقول الرسالة مش فلوس، وكلمة بتقول العملية ما تمتش. وتحتهم كلمات المستخدم
// نفسه، وكل واحدة جنبها معناها والحساب اللي بتروح عليه.
import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'keywords.dart';
import 'money_format.dart';

class KeywordsPage extends StatefulWidget {
  const KeywordsPage({
    super.key,
    required this.load,
    this.canEdit = false,
    this.onAdd,
    this.onRemove,
    this.acceptedCount,
    this.loadOrphans,
    this.loadAccounts,
  });

  final Future<List<KeywordEntry>> Function() load;

  /// إضافة كلمة: الكلمة ومعناها والحساب اللي بتروح عليه (اختياري).
  final Future<KeywordEntry> Function(
    String word,
    KeywordMeaning meaning,
    int? accountId,
  )?
  onAdd;

  /// شيل كلمة بمعرّفها.
  final Future<void> Function(int id)? onRemove;

  /// عدد الرسايل اللي الكلمة دي قبلتها — بيتقال قبل ما تتشال.
  final Future<int> Function(String word)? acceptedCount;

  /// الرسايل اللي اتقبلت بكلمة اتشالت، عشان ما تختفيش.
  final Future<List<Map<String, Object?>>> Function()? loadOrphans;

  /// الحسابات اللي الكلمة تقدر تروح عليها.
  final Future<List<Map<String, dynamic>>> Function()? loadAccounts;

  /// الإضافة والشيل بيتفتحوا بعد ما المستخدم يوافق على الكلمات. الشاشة
  /// بتعرض القايمة في الحالتين، عشان اللي بيوافق يشوف اللي هيشتغل.
  final bool canEdit;

  @override
  State<KeywordsPage> createState() => _KeywordsPageState();
}

class _KeywordsPageState extends State<KeywordsPage> {
  late Future<List<KeywordEntry>> _entries = widget.load();
  Future<List<Map<String, Object?>>> _orphans =
      Future<List<Map<String, Object?>>>.value(<Map<String, Object?>>[]);

  @override
  void initState() {
    super.initState();
    _reloadOrphans();
  }

  void _reloadOrphans() {
    final Future<List<Map<String, Object?>>> Function()? load =
        widget.loadOrphans;
    if (load == null) return;
    _orphans = load();
  }

  void _refresh() {
    _reloadOrphans();
    setState(() => _entries = widget.load());
  }

  void _notify(String message) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));

  Future<void> _add() async {
    final Future<KeywordEntry> Function(String, KeywordMeaning, int?)? add =
        widget.onAdd;
    if (add == null) return;
    final List<Map<String, dynamic>> accounts = widget.loadAccounts == null
        ? <Map<String, dynamic>>[]
        : await widget.loadAccounts!();
    if (!mounted) return;
    final (String, KeywordMeaning, int?)? result =
        await showModalBottomSheet<(String, KeywordMeaning, int?)>(
          context: context,
          isScrollControlled: true,
          backgroundColor: Theme.of(context).colorScheme.surfaceContainerLow,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
          ),
          builder: (BuildContext context) =>
              _AddKeywordSheet(accounts: accounts),
        );
    if (result == null) return;
    try {
      await add(result.$1, result.$2, result.$3);
      if (!mounted) return;
      _refresh();
      _notify('الكلمة اتضافت. الرسايل الجديدة هتتقري بيها من دلوقتي.');
    } catch (error) {
      if (mounted) _notify('ما قدرناش نضيف الكلمة: $error');
    }
  }

  Future<void> _remove(KeywordEntry entry) async {
    final Future<void> Function(int)? remove = widget.onRemove;
    if (remove == null || entry.id == null) return;
    final int accepted = widget.acceptedCount == null
        ? 0
        : await widget.acceptedCount!(entry.word);
    if (!mounted) return;
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: Theme.of(context).colorScheme.surfaceContainerLow,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Text('تشيل «${entry.word}»؟'),
          content: Text(
            accepted == 0
                ? 'الكلمة دي ما قبلتش رسايل لسه. شيلها والرسايل الجديدة '
                      'هترجع للقواعد اللي قبلها.'
                : 'الكلمة دي قبلت $accepted رسالة. الرسايل دي بتفضل حركات '
                      'بمبالغها، وهتظهر في «رسايل اتشالت من الكلمات» تحت.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(
                'سيبها',
                style: TextStyle(color: Theme.of(context).primaryColor),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(
                'شيلها',
                style: TextStyle(
                  color: AppColors.debit(context),
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    await remove(entry.id!);
    if (!mounted) return;
    _refresh();
    _notify('الكلمة اتشالت. الرسايل اللي قبلتها فضلت مكانها.');
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('قايمة الكلمات'),
          actions: <Widget>[
            if (widget.canEdit && widget.onAdd != null)
              TextButton.icon(
                key: const Key('keywords-add'),
                onPressed: _add,
                icon: const Icon(Icons.add, size: 18),
                label: const Text('أضف كلمة'),
              ),
          ],
        ),
        body: FutureBuilder<List<KeywordEntry>>(
          future: _entries,
          builder:
              (BuildContext context, AsyncSnapshot<List<KeywordEntry>> result) {
                if (result.hasError) {
                  return Center(
                    child: TextButton(
                      onPressed: _refresh,
                      child: const Text('التحميل ماكملش. جرّب تاني'),
                    ),
                  );
                }
                if (result.connectionState != ConnectionState.done ||
                    !result.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final List<KeywordEntry> all = result.data!;
                final List<KeywordEntry> mine = all
                    .where((KeywordEntry entry) => !entry.builtIn)
                    .toList();
                final List<KeywordEntry> income = all
                    .where(
                      (KeywordEntry e) => e.meaning == KeywordMeaning.income,
                    )
                    .toList();
                final List<KeywordEntry> expense = all
                    .where(
                      (KeywordEntry e) => e.meaning == KeywordMeaning.expense,
                    )
                    .toList();
                final List<KeywordEntry> notMoney = all
                    .where(
                      (KeywordEntry e) =>
                          e.meaning == KeywordMeaning.notMoney &&
                          !e.onlyWithoutMovement,
                    )
                    .toList();
                final List<KeywordEntry> balanceOrOffer = all
                    .where(
                      (KeywordEntry e) =>
                          e.meaning == KeywordMeaning.notMoney &&
                          e.onlyWithoutMovement,
                    )
                    .toList();
                final List<KeywordEntry> declined = all
                    .where(
                      (KeywordEntry e) => e.meaning == KeywordMeaning.declined,
                    )
                    .toList();

                return ListView(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 28),
                  children: <Widget>[
                    _Header(
                      builtInCount: all.length - mine.length,
                      mineCount: mine.length,
                    ),
                    const SizedBox(height: 14),
                    _Section(
                      key: const Key('keywords-section-income'),
                      title: 'بتخلّي الرسالة دخل',
                      titleEn: 'Money in',
                      note: 'الفلوس داخلة أو راجعة: إيداع، استرداد، كاش باك.',
                      entries: income,
                    ),
                    _Section(
                      key: const Key('keywords-section-expense'),
                      title: 'بتخلّي الرسالة مصروف',
                      titleEn: 'Money out',
                      note: 'الفلوس خارجة: خصم، سحب، شراء، رسوم.',
                      entries: expense,
                    ),
                    _Section(
                      key: const Key('keywords-section-not-money'),
                      title: 'بتقول الرسالة مش فلوس',
                      titleEn: 'Not money',
                      note:
                          'كود تحقق أو كشف حساب — مش حركة، ومالهاش مبلغ أصلاً.',
                      entries: notMoney,
                    ),
                    _Section(
                      key: const Key('keywords-section-balance'),
                      title: 'إشعار رصيد أو عرض',
                      titleEn: 'Balance or offer',
                      note:
                          'رسالة بتقول الرصيد وبس، أو عرض بحد ائتماني — مش '
                          'فلوس اتحركت. وبتتشال لو الرسالة فيها حركة حقيقية.',
                      entries: balanceOrOffer,
                    ),
                    _Section(
                      key: const Key('keywords-section-declined'),
                      title: 'بتقول العملية ما تمتش',
                      titleEn: 'Declined',
                      note: 'البنك رفض العملية، فمفيش فلوس اتحركت.',
                      entries: declined,
                    ),
                    const SizedBox(height: 6),
                    _MyWords(
                      entries: mine,
                      canEdit: widget.canEdit,
                      onRemove: widget.onRemove == null ? null : _remove,
                    ),
                    if (widget.loadOrphans != null) _Orphans(future: _orphans),
                  ],
                );
              },
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.builtInCount, required this.mineCount});

  final int builtInCount;
  final int mineCount;

  @override
  Widget build(BuildContext context) {
    final TextStyle secondary = TextStyle(
      fontSize: 12,
      height: 1.55,
      color: AppColors.secondaryText(context),
    );
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                Icons.text_fields,
                size: 20,
                color: Theme.of(context).primaryColor,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'الكلمة هي اللي بتقرر',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'الكلمة اللي هنا هي اللي بتقرر: لو فيها كلمة مصروف أو دخل، الرسالة '
            'بتتسجّل حركة بالمعنى ده، ولو الكلمة ليها حساب بتروح عليه. ولو '
            'فيها كلمة «مش فلوس»، الرسالة ما بتتسجّلش. الكلمات اللي تحت جاهزة '
            'من التطبيق، وأي كلمة تضيفها انت بتبقى أقوى منها.',
            style: secondary,
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              _Count(
                value: '$builtInCount',
                label: 'كلمة جاهزة',
                color: AppColors.secondaryText(context),
              ),
              const SizedBox(width: 18),
              _Count(
                value: '$mineCount',
                label: 'كلمة من عندك',
                color: Theme.of(context).primaryColor,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Count extends StatelessWidget {
  const _Count({required this.value, required this.label, required this.color});

  final String value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: <Widget>[
        Text(
          value,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: AppColors.secondaryText(context),
          ),
        ),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    super.key,
    required this.title,
    required this.titleEn,
    required this.note,
    required this.entries,
  });

  final String title;
  final String titleEn;
  final String note;
  final List<KeywordEntry> entries;

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) return const SizedBox.shrink();
    final Color color = entries.first.meaning.color(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 14,
                        height: 1.3,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      titleEn,
                      style: TextStyle(
                        fontSize: 10,
                        color: AppColors.secondaryText(context),
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                '${entries.length}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: AppColors.secondaryText(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            note,
            style: TextStyle(
              fontSize: 11,
              height: 1.5,
              color: AppColors.secondaryText(context),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              for (final KeywordEntry entry in entries)
                _Chip(entry: entry, color: color),
            ],
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.entry, required this.color});

  final KeywordEntry entry;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: Key('keyword-chip-${entry.word}'),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text.rich(
        TextSpan(
          children: <InlineSpan>[
            if (entry.isEnglish)
              TextSpan(
                text: 'EN ',
                style: TextStyle(
                  fontSize: 8,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.4,
                  color: color.withOpacity(0.6),
                ),
              ),
            TextSpan(text: entry.word),
          ],
        ),
        style: TextStyle(
          fontSize: 12,
          height: 1.25,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

class _MyWords extends StatelessWidget {
  const _MyWords({required this.entries, required this.canEdit, this.onRemove});

  final List<KeywordEntry> entries;
  final bool canEdit;
  final Future<void> Function(KeywordEntry entry)? onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('keywords-section-mine'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                Icons.person_outline,
                size: 18,
                color: Theme.of(context).primaryColor,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'كلماتك أنت',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (entries.isEmpty)
            Text(
              'لسه مفيش كلمة من عندك. الكلمة اللي تضيفها بتختار معناها '
              'وحسابها، وبتغلب الكلمة الجاهزة لو الاتنين في نفس الرسالة.',
              style: TextStyle(
                fontSize: 12,
                height: 1.55,
                color: AppColors.secondaryText(context),
              ),
            )
          else
            for (final KeywordEntry entry in entries)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        entry.word,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      entry.meaning.labelAr,
                      style: TextStyle(
                        fontSize: 11,
                        color: entry.meaning.color(context),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      entry.accountLabel ?? 'أي حساب يطابق',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.secondaryText(context),
                      ),
                    ),
                    if (onRemove != null)
                      IconButton(
                        key: Key('keyword-remove-${entry.word}'),
                        tooltip: 'شيل الكلمة',
                        iconSize: 18,
                        onPressed: () => onRemove!(entry),
                        icon: const Icon(Icons.delete_outline),
                      ),
                  ],
                ),
              ),
          if (!canEdit) ...<Widget>[
            const SizedBox(height: 12),
            Text(
              'الإضافة والشيل هيتفتحوا بعد ما توافق على الكلمات اللي فوق.',
              style: TextStyle(
                fontSize: 11,
                height: 1.5,
                color: AppColors.secondaryText(context),
              ),
            ),
          ],
          const SizedBox(height: 10),
          Text(
            'لو شلت كلمة، الرسايل اللي كانت اتقبلت بيها بتفضل حركات مكانها '
            'بمبالغها، وبتظهر في قايمة «رسايل اتشالت من الكلمات» عشان تشوفها.',
            style: TextStyle(
              fontSize: 11,
              height: 1.5,
              color: AppColors.secondaryText(context),
            ),
          ),
        ],
      ),
    );
  }
}

/// ورقة إضافة كلمة: الكلمة، معناها، والحساب اللي بتروح عليه.
///
/// الحساب اختياري: كلمة من غير حساب بتقرر المعنى بس، والحساب بيتحدد
/// بالمطابقة زي الأول.
class _AddKeywordSheet extends StatefulWidget {
  const _AddKeywordSheet({required this.accounts});

  final List<Map<String, dynamic>> accounts;

  @override
  State<_AddKeywordSheet> createState() => _AddKeywordSheetState();
}

class _AddKeywordSheetState extends State<_AddKeywordSheet> {
  final TextEditingController _word = TextEditingController();
  KeywordMeaning _meaning = KeywordMeaning.expense;
  int? _accountId;
  String? _error;

  @override
  void dispose() {
    _word.dispose();
    super.dispose();
  }

  void _submit() {
    final String word = _word.text.trim();
    if (word.length < 2) {
      setState(() => _error = 'الكلمة قصيرة أوي');
      return;
    }
    Navigator.pop(context, (word, _meaning, _accountId));
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          16,
          16,
          16 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text(
              'كلمة جديدة',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('keyword-word-field'),
              controller: _word,
              autofocus: true,
              decoration: InputDecoration(
                labelText: 'الكلمة زي ما البنك بيكتبها',
                hintText: 'مثال: كشف',
                errorText: _error,
                // الحدود بلون التطبيق: البنفسجي الافتراضي مش من الهوية.
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(
                    color: AppColors.secondaryText(context).withOpacity(0.5),
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(
                    color: Theme.of(context).primaryColor,
                    width: 2,
                  ),
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'المعنى',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              children: <Widget>[
                for (final KeywordMeaning meaning in KeywordMeaning.values)
                  ChoiceChip(
                    key: Key('keyword-meaning-${meaning.name}'),
                    label: Text(meaning.labelAr),
                    selected: _meaning == meaning,
                    // ألوان التطبيق مش ألوان ماتيريال الافتراضية: البنفسجي
                    // اللي بيطلع لوحده مش من الهوية.
                    selectedColor: Theme.of(context).primaryColor
                        .withOpacity(0.18),
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: _meaning == meaning
                          ? FontWeight.bold
                          : FontWeight.normal,
                      color: _meaning == meaning
                          ? Theme.of(context).primaryColor
                          : null,
                    ),
                    onSelected: (_) => setState(() => _meaning = meaning),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<int?>(
              key: const Key('keyword-account-field'),
              value: _accountId,
              decoration: InputDecoration(
                labelText: 'الحساب (اختياري)',
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(
                    color: AppColors.secondaryText(context).withOpacity(0.5),
                  ),
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              items: <DropdownMenuItem<int?>>[
                const DropdownMenuItem<int?>(
                  value: null,
                  child: Text('أي حساب يطابق'),
                ),
                for (final Map<String, dynamic> account in widget.accounts)
                  DropdownMenuItem<int?>(
                    value: account['id'] as int,
                    child: Text(
                      '${account['bank_name']} • ${account['last4']}',
                    ),
                  ),
              ],
              onChanged: (int? value) => setState(() => _accountId = value),
            ),
            const SizedBox(height: 14),
            Row(
              children: <Widget>[
                Expanded(
                  child: FilledButton(
                    key: const Key('keyword-save'),
                    style: FilledButton.styleFrom(
                      backgroundColor: Theme.of(context).primaryColor,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(44),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: _submit,
                    child: const Text('احفظ'),
                  ),
                ),
                const SizedBox(width: 8),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('إلغاء'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// «رسايل اتشالت من الكلمات»: الرسايل اللي كانت بتتقبل بكلمة المستخدم بعد ما
/// شالها. الحركة نفسها فضلت في القايمة بمبلغها؛ القسم ده بيوريها عشان ما
/// تختفيش من عينه.
class _Orphans extends StatelessWidget {
  const _Orphans({required this.future});

  final Future<List<Map<String, Object?>>> future;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, Object?>>>(
      future: future,
      builder:
          (
            BuildContext context,
            AsyncSnapshot<List<Map<String, Object?>>> snapshot,
          ) {
            final List<Map<String, Object?>> rows =
                snapshot.data ?? const <Map<String, Object?>>[];
            if (rows.isEmpty) return const SizedBox.shrink();
            return Container(
              key: const Key('keywords-orphans'),
              margin: const EdgeInsets.only(top: 12),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'رسايل اتشالت من الكلمات (${rows.length})',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'دي حركات اتقبلت بكلمة شلتها. فضلت بمبالغها ومحسوبة زي ما '
                    'هي، والقايمة دي بتوريهالك عشان تعرفها.',
                    style: TextStyle(
                      fontSize: 11,
                      height: 1.5,
                      color: AppColors.secondaryText(context),
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (final Map<String, Object?> row in rows.take(20))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              '${row['title'] ?? ''} · ${row['keyword_word'] ?? ''}',
                              style: const TextStyle(fontSize: 12),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Text(
                            // formatMoney زي باقي التطبيق: فواصل الآلاف و«ج.م»
                            // بالشكل الموحّد. الرقم نفسه جنيه من الخزنة
                            // (queryPounds)، فمفيش أي تحويل هنا — تنسيق بس.
                            row['amount'] == null
                                ? ''
                                : formatMoney(row['amount'] as num),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            );
          },
    );
  }
}
