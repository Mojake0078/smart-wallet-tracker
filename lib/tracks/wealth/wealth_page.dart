// شاشة «الثروة»: صافي اللي ليه واللي عليه، وتوزيعه، واتجاهه.
//
// الشاشة محلية بالكامل: بتقرا الحسابات والأقساط من قاعدة بيانات التطبيق،
// والأصول اللي هو بيدخّلها من جداول المسار، والذهب بسعر الجرام اللي هو كتبه.
// مفيش أي رقم بيتجاب من برّه، وكل رقم على الشاشة بيقول جاي من فين.
//
// الرقم اللي مالوش مصدر بيتقال صريح: «مش محسوب» — مش صفر. والاتجاه مش بيتقال
// إلا لما يبقى فيه لقطتين على الأقل، وعمره ما بيتقال من رقم واحد.
library;

import 'package:flutter/material.dart';

import '../../app_colors.dart';
import '../../app_icons.dart';
import '../../instalments.dart';
import '../../main.dart' show DatabaseService;
import '../../money_format.dart';
import 'gold_invoice_page.dart';
import 'wealth_models.dart';
import 'wealth_store.dart';
import 'wealth_text.dart';
import 'wealth_widgets.dart';
import 'zakat_page.dart';

class WealthPage extends StatefulWidget {
  const WealthPage({
    super.key,
    this.store,
    this.loadAccounts,
    this.loadPlans,
    this.now,
  });

  final WealthStore? store;
  final Future<List<Map<String, dynamic>>> Function()? loadAccounts;
  final Future<List<InstalmentPlan>> Function()? loadPlans;
  final DateTime Function()? now;

  @override
  State<WealthPage> createState() => _WealthPageState();
}

class _WealthPageState extends State<WealthPage> {
  late final WealthStore _store = widget.store ?? WealthStore();
  late final DateTime Function() _now = widget.now ?? DateTime.now;

  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _accounts = <Map<String, dynamic>>[];
  List<InstalmentPlan> _plans = <InstalmentPlan>[];
  List<ManualAsset> _assets = <ManualAsset>[];
  List<GoldHolding> _gold = <GoldHolding>[];
  GoldRate? _rate;
  WealthTrend? _trend;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<List<Map<String, dynamic>>> _accountsSource() =>
      widget.loadAccounts?.call() ?? DatabaseService.instance.getAccounts();

  Future<List<InstalmentPlan>> _plansSource() =>
      widget.loadPlans?.call() ?? DatabaseService.instance.getInstalmentPlans();

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final List<Map<String, dynamic>> accounts = await _accountsSource();
      final List<InstalmentPlan> plans = await _plansSource();
      final List<ManualAsset> assets = await _store.assets();
      final List<GoldHolding> gold = await _store.gold();
      final GoldRate? rate = await _store.goldRate();
      final WealthBreakdown breakdown = computeWealth(
        accounts: accounts,
        plans: plans,
        manualAssets: assets,
        gold: gold,
        rate: rate,
      );
      // اللقطة اليومية: بتتكتب بعد الحساب، ومفتاحها اليوم، فآخر رقم في اليوم
      // هو اللي بيفضل. الاتجاه بيتقري من اللقطات دي.
      final DateTime now = _now();
      await _store.saveSnapshot(
        WealthSnapshot(
          day: snapshotDay(now),
          netEgp: breakdown.net,
          assetsEgp: breakdown.assetsTotal,
          debtsEgp: breakdown.debtsTotal,
        ),
        now: now,
      );
      final List<WealthSnapshot> snapshots = await _store.snapshots();
      if (!mounted) return;
      setState(() {
        _accounts = accounts;
        _plans = plans;
        _assets = assets;
        _gold = gold;
        _rate = rate;
        _trend = trendFrom(snapshots);
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = 'التحميل ماكملش';
        _loading = false;
      });
    }
  }

  WealthBreakdown get _breakdown => computeWealth(
    accounts: _accounts,
    plans: _plans,
    manualAssets: _assets,
    gold: _gold,
    rate: _rate,
  );

  void _notify(String message) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));

  Future<void> _editGoldRate() async {
    final double? value = await showModalBottomSheet<double>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerLow,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (BuildContext context) =>
          _GoldRateSheet(current: _rate, now: _now()),
    );
    if (value == null) return;
    await _store.saveGoldRate(value, now: _now());
    await _load();
    if (!mounted) return;
    _notify('سعر الجرام اتحفظ بتاريخ النهاردة.');
  }

  Future<void> _addAsset() async {
    final _NewAsset? result = await showModalBottomSheet<_NewAsset>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerLow,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (BuildContext context) => const _AddAssetSheet(),
    );
    if (result == null) return;
    await _store.addAsset(
      kind: result.kind,
      name: result.name,
      valueEgp: result.value,
      now: _now(),
    );
    await _load();
    if (!mounted) return;
    _notify('الأصل اتضاف.');
  }

  Future<void> _addGold() async {
    final _NewGold? result = await showModalBottomSheet<_NewGold>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerLow,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (BuildContext context) =>
          _AddGoldSheet(rate: _rate, now: _now()),
    );
    if (result == null) return;
    await _store.addGold(karat: result.karat, grams: result.grams, now: _now());
    await _load();
    if (!mounted) return;
    _notify('الذهب اتضاف.');
  }

  Future<void> _deleteLine(WealthLine line) async {
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: Theme.of(context).colorScheme.surfaceContainerLow,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Text('تشيل «${line.label}»؟'),
          content: const Text(
            'الصف بيتشال من الثروة، والحساب بيتحدّث على طول.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('سيبها'),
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
    if (line.key.startsWith('asset:')) {
      await _store.deleteAsset(int.parse(line.key.substring(6)));
    } else if (line.key.startsWith('gold:')) {
      final int karat = int.parse(line.key.substring(5));
      for (final GoldHolding holding in _gold) {
        if (holding.karat == karat) {
          await _store.deleteGold(holding.id);
        }
      }
    }
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('الثروة'),
          actions: <Widget>[
            IconButton(
              key: const Key('wealth-refresh'),
              tooltip: 'تحديث',
              onPressed: _load,
              icon: const Icon(AppIcons.arrowClockwise),
            ),
          ],
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
            ? Center(
                child: TextButton(
                  key: const Key('wealth-retry'),
                  onPressed: _load,
                  child: Text('$_error — جرّب تاني'),
                ),
              )
            : _buildBody(context),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    final WealthBreakdown breakdown = _breakdown;
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 28),
      children: <Widget>[
        _netWorthCard(context, breakdown),
        _trendCard(context),
        if (breakdown.allocation.isNotEmpty)
          _allocationCard(context, breakdown),
        WealthSectionTitle(
          'اللي ليك',
          trailing: TextButton.icon(
            key: const Key('wealth-add-asset'),
            onPressed: _addAsset,
            icon: const Icon(Icons.add, size: 18),
            label: const Text('ضيف أصل'),
          ),
        ),
        WealthCard(
          children: <Widget>[
            if (breakdown.assets.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(
                  'لسه مفيش أصول مسجّلة. الفلوس اللي في حساباتك بتتحسب لوحدها، '
                  'وأي حاجة تانية (عقار، شهادات، ذهب) بتضيفها من «ضيف أصل».',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.secondaryText(context),
                  ),
                ),
              ),
            for (final WealthLine line in breakdown.assets)
              AmountRow(
                key: Key('wealth-line-${line.key}'),
                label: line.label,
                detail: line.detail,
                amount: line.amount,
                trailing:
                    line.key.startsWith('asset:') ||
                        line.key.startsWith('gold:')
                    ? IconButton(
                        key: Key('wealth-delete-${line.key}'),
                        tooltip: 'شيل',
                        onPressed: () => _deleteLine(line),
                        icon: Icon(
                          AppIcons.x,
                          size: 16,
                          color: AppColors.secondaryText(context),
                        ),
                      )
                    : null,
              ),
            const Divider(height: 18),
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: TextButton.icon(
                      key: const Key('wealth-add-gold'),
                      onPressed: _addGold,
                      icon: const Icon(AppIcons.coins, size: 18),
                      label: const Text('ضيف ذهب بالجرام'),
                    ),
                  ),
                  Expanded(
                    child: TextButton.icon(
                      key: const Key('wealth-open-rate'),
                      onPressed: _editGoldRate,
                      icon: const Icon(AppIcons.tag, size: 18),
                      label: const Text('سعر جرام الذهب'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const WealthSectionTitle('اللي عليك'),
        WealthCard(
          children: <Widget>[
            if (breakdown.debts.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(
                  'مفيش حاجة عليك مسجّلة: لا كروت ائتمان عليها رصيد ولا أقساط شغالة.',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.secondaryText(context),
                  ),
                ),
              ),
            for (final WealthLine line in breakdown.debts)
              AmountRow(
                key: Key('wealth-debt-${line.key}'),
                label: line.label,
                detail: line.detail,
                amount: line.amount,
                amountStyle: TextStyle(
                  fontSize: 14,
                  color: AppColors.debit(context),
                ),
              ),
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'اللي عليك بيتقرا من حساباتك وأقساطك في التطبيق — مايتكتبش هنا.',
                style: TextStyle(
                  fontSize: 11,
                  color: AppColors.secondaryText(context),
                ),
              ),
            ),
          ],
        ),
        const WealthSectionTitle('حسابات'),
        WealthCard(
          padding: EdgeInsets.zero,
          children: <Widget>[
            ActionRow(
              key: const Key('wealth-open-zakat'),
              icon: AppIcons.handsPraying,
              title: 'حاسبة الزكاة',
              subtitle: 'على أموالك، بسعر جرام بتكتبه أنت',
              onTap: () async {
                await Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(
                    builder: (BuildContext context) =>
                        ZakatPage(store: _store, now: _now),
                  ),
                );
                await _load();
              },
              trailing: const Icon(AppIcons.caretLeft, size: 16),
            ),
            ActionRow(
              key: const Key('wealth-open-invoice'),
              icon: AppIcons.receipt,
              title: 'فاتورة الصاغة',
              subtitle: 'صوّر الفاتورة واكتب المبلغ بإيدك',
              onTap: () async {
                await Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(
                    builder: (BuildContext context) =>
                        GoldInvoicePage(store: _store, now: _now),
                  ),
                );
                await _load();
              },
              trailing: const Icon(AppIcons.caretLeft, size: 16),
            ),
          ],
        ),
      ],
    );
  }

  Widget _netWorthCard(BuildContext context, WealthBreakdown breakdown) {
    return WealthCard(
      children: <Widget>[
        Text(
          'صافي ثروتك',
          style: TextStyle(
            fontSize: 13,
            color: AppColors.secondaryText(context),
          ),
        ),
        const SizedBox(height: 6),
        MoneyText(
          formatMoney(breakdown.net),
          key: const Key('wealth-net'),
          style: const TextStyle(fontSize: 30, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 10),
        Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'لك',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.secondaryText(context),
                    ),
                  ),
                  MoneyText(
                    formatMoney(breakdown.assetsTotal),
                    style: TextStyle(
                      fontSize: 14,
                      color: AppColors.credit(context),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'عليك',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.secondaryText(context),
                    ),
                  ),
                  MoneyText(
                    formatMoney(breakdown.debtsTotal),
                    style: TextStyle(
                      fontSize: 14,
                      color: AppColors.debit(context),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (breakdown.incomplete) ...<Widget>[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFF59E0B).withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: <Widget>[
                const Icon(
                  AppIcons.warning,
                  size: 16,
                  color: Color(0xFFB45309),
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'الذهب مش محسوب في الرقم ده: مفيش سعر جرام مكتوب.',
                    key: Key('wealth-missing-rate'),
                    style: TextStyle(fontSize: 12),
                  ),
                ),
                TextButton(
                  key: const Key('wealth-missing-rate-cta'),
                  onPressed: _editGoldRate,
                  child: const Text('اكتب السعر'),
                ),
              ],
            ),
          ),
        ],
        if (!breakdown.incomplete && _rate != null) ...<Widget>[
          const SizedBox(height: 8),
          Text(
            'الذهب محسوب بسعر كتبته أنت: '
            '${formatMoney(_rate!.perGram24)} للجرام عيار 24 — '
            '${dateLabel(_rate!.enteredAt)}',
            key: const Key('wealth-rate-note'),
            style: TextStyle(
              fontSize: 11,
              color: AppColors.secondaryText(context),
            ),
          ),
        ],
      ],
    );
  }

  Widget _trendCard(BuildContext context) {
    final WealthTrend? trend = _trend;
    if (trend == null) {
      return WealthCard(
        children: <Widget>[
          Text(
            'الاتجاه بيبان بعد ما يبقى فيه يومين على الأقل من الأرقام. '
            'النهاردة أول لقطة.',
            key: const Key('wealth-trend-none'),
            style: TextStyle(
              fontSize: 12,
              color: AppColors.secondaryText(context),
            ),
          ),
        ],
      );
    }
    final bool up = trend.isUp;
    final Color color = up
        ? AppColors.credit(context)
        : AppColors.debit(context);
    return WealthCard(
      children: <Widget>[
        Row(
          children: <Widget>[
            Icon(
              up ? AppIcons.trendUp : AppIcons.arrowDown,
              size: 18,
              color: color,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: MoneyText(
                formatMoney(trend.change, showPlus: true),
                key: const Key('wealth-trend-change'),
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'من ${dateLabel(trend.fromDay)} — ${trend.days} يوم',
          key: const Key('wealth-trend-period'),
          style: TextStyle(
            fontSize: 12,
            color: AppColors.secondaryText(context),
          ),
        ),
      ],
    );
  }

  Widget _allocationCard(BuildContext context, WealthBreakdown breakdown) {
    return WealthCard(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text(
            'التوزيع',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: AppColors.secondaryText(context),
            ),
          ),
        ),
        for (final AllocationSlice slice in breakdown.allocation)
          AllocationBar(
            label: slice.kind.label,
            amount: slice.amount,
            share: slice.share,
            color: kindColor(context, slice.kind.label),
          ),
      ],
    );
  }
}

class _NewAsset {
  const _NewAsset(this.kind, this.name, this.value);
  final String kind;
  final String name;
  final double value;
}

class _NewGold {
  const _NewGold(this.karat, this.grams);
  final int karat;
  final double grams;
}

/// شيت «ضيف أصل».
class _AddAssetSheet extends StatefulWidget {
  const _AddAssetSheet();

  @override
  State<_AddAssetSheet> createState() => _AddAssetSheetState();
}

class _AddAssetSheetState extends State<_AddAssetSheet> {
  String _kind = 'cash';
  final TextEditingController _name = TextEditingController();
  final TextEditingController _value = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _value.dispose();
    super.dispose();
  }

  void _submit() {
    final double? value = double.tryParse(_value.text.trim());
    if (value == null || value <= 0) {
      setState(() => _error = 'اكتب قيمة أكبر من صفر.');
      return;
    }
    final String name = _name.text.trim().isEmpty
        ? manualAssetKindLabel(_kind)
        : _name.text.trim();
    Navigator.pop(context, _NewAsset(_kind, name, value));
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
        left: 16,
        right: 16,
        top: 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const Text(
            'ضيف أصل',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: <Widget>[
              for (final String kind in kManualAssetKinds)
                ChoiceChip(
                  key: Key('asset-kind-$kind'),
                  label: Text(manualAssetKindLabel(kind)),
                  selected: _kind == kind,
                  onSelected: (_) => setState(() => _kind = kind),
                ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('asset-name'),
            controller: _name,
            decoration: const InputDecoration(
              labelText: 'اسم الأصل (اختياري)',
              helperText: 'مثلاً «شقة المعادي» أو «شهادة البنك»',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            key: const Key('asset-value'),
            controller: _value,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textDirection: TextDirection.ltr,
            decoration: const InputDecoration(labelText: 'القيمة بالجنيه'),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _error!,
                style: TextStyle(fontSize: 12, color: AppColors.debit(context)),
              ),
            ),
          const SizedBox(height: 14),
          FilledButton(
            key: const Key('asset-save'),
            onPressed: _submit,
            child: const Text('احفظ'),
          ),
        ],
      ),
    );
  }
}

/// شيت «ضيف ذهب»: العيار والوزن، والسعر اللي هيحسب بيه.
class _AddGoldSheet extends StatefulWidget {
  const _AddGoldSheet({required this.rate, required this.now});

  final GoldRate? rate;
  final DateTime now;

  @override
  State<_AddGoldSheet> createState() => _AddGoldSheetState();
}

class _AddGoldSheetState extends State<_AddGoldSheet> {
  int _karat = 21;
  final TextEditingController _grams = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _grams.dispose();
    super.dispose();
  }

  void _submit() {
    final double? grams = double.tryParse(_grams.text.trim());
    if (grams == null || grams <= 0) {
      setState(() => _error = 'اكتب وزن أكبر من صفر.');
      return;
    }
    Navigator.pop(context, _NewGold(_karat, grams));
  }

  @override
  Widget build(BuildContext context) {
    final GoldRate? rate = widget.rate;
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
        left: 16,
        right: 16,
        top: 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const Text(
            'ضيف ذهب',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          Text(
            rate == null
                ? 'مفيش سعر جرام مكتوب، فالذهب هيتسجل من غير قيمة لحد ما تكتبه.'
                : 'قيمته هتتحسب بسعرك: ${formatMoney(rate.perGram(_karat))} '
                      'للجرام عيار $_karat.',
            style: TextStyle(
              fontSize: 12,
              color: AppColors.secondaryText(context),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: <Widget>[
              for (final int karat in <int>[24, 22, 21, 18, 14])
                ChoiceChip(
                  key: Key('gold-karat-$karat'),
                  label: Text('عيار $karat'),
                  selected: _karat == karat,
                  onSelected: (_) => setState(() => _karat = karat),
                ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('gold-grams'),
            controller: _grams,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textDirection: TextDirection.ltr,
            decoration: const InputDecoration(labelText: 'الوزن بالجرام'),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _error!,
                style: TextStyle(fontSize: 12, color: AppColors.debit(context)),
              ),
            ),
          const SizedBox(height: 14),
          FilledButton(
            key: const Key('gold-save'),
            onPressed: _submit,
            child: const Text('احفظ'),
          ),
        ],
      ),
    );
  }
}

/// شيت «سعر جرام الذهب»: رقم بيكتبه المستخدم، ومكتوب تاريخ كتابته.
class _GoldRateSheet extends StatefulWidget {
  const _GoldRateSheet({required this.current, required this.now});

  final GoldRate? current;
  final DateTime now;

  @override
  State<_GoldRateSheet> createState() => _GoldRateSheetState();
}

class _GoldRateSheetState extends State<_GoldRateSheet> {
  late final TextEditingController _rate = TextEditingController(
    text: widget.current == null
        ? ''
        : widget.current!.perGram24.toStringAsFixed(0),
  );
  String? _error;

  @override
  void dispose() {
    _rate.dispose();
    super.dispose();
  }

  void _submit() {
    final double? value = double.tryParse(_rate.text.trim());
    if (value == null || value <= 0) {
      setState(() => _error = 'اكتب سعر أكبر من صفر.');
      return;
    }
    Navigator.pop(context, value);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
        left: 16,
        right: 16,
        top: 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const Text(
            'سعر جرام الذهب',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          Text(
            widget.current == null
                ? 'اكتب سعر جرام عيار 24 اللي تعرفه النهاردة. التطبيق '
                      'مابيجيبش أسعار من النت، فالرقم ده بتاعك إنت.'
                : 'آخر سعر كتبته: ${formatMoney(widget.current!.perGram24)} '
                      'يوم ${dateLabel(widget.current!.enteredAt)}. '
                      'التطبيق مابيجيبش أسعار من النت.',
            key: const Key('rate-sheet-note'),
            style: TextStyle(
              fontSize: 12,
              color: AppColors.secondaryText(context),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('rate-field'),
            controller: _rate,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textDirection: TextDirection.ltr,
            decoration: const InputDecoration(
              labelText: 'سعر جرام عيار 24 بالجنيه',
              helperText: 'العيارات التانية بتتحسب منه بنسبة العيار',
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _error!,
                style: TextStyle(fontSize: 12, color: AppColors.debit(context)),
              ),
            ),
          const SizedBox(height: 14),
          FilledButton(
            key: const Key('rate-save'),
            onPressed: _submit,
            child: Text(widget.current == null ? 'احفظ السعر' : 'حدّث السعر'),
          ),
        ],
      ),
    );
  }
}
