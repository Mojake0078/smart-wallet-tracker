// شاشة «حاسبة الزكاة»: على أمواله هو، وبسعر جرام بيكتبه هو.
//
// الحاجة اللي الشاشة بتصرّ عليها: السعر اللي الحساب ماشي بيه ظاهر وقابل
// للتعديل، ومكتوب جنبه إمتى كتبه. مفيش سعر افتراضي بيتحسب عليه، ومفيش سعر
// بيتجاب من برّه. ولو ما كتبش سعر، الشاشة بتقول «محتاجة سعر» بدل ما تحسب
// برقم من عندها.
//
// والنصاب مكتوب بالحرف: 85 جرام من الذهب عيار 24. والنسبة 2.5٪. والحسبة دي
// على أرقامه، مش فتوى — والكلام ده مكتوب على الشاشة.
library;

import 'package:flutter/material.dart';

import '../../app_colors.dart';
import '../../app_icons.dart';
import '../../instalments.dart';
import '../../main.dart' show DatabaseService;
import '../../money_format.dart';
import 'wealth_models.dart';
import 'wealth_store.dart';
import 'wealth_text.dart';
import 'wealth_widgets.dart';
import 'zakat.dart';

class ZakatPage extends StatefulWidget {
  const ZakatPage({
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
  State<ZakatPage> createState() => _ZakatPageState();
}

class _ZakatPageState extends State<ZakatPage> {
  late final WealthStore _store = widget.store ?? WealthStore();
  late final DateTime Function() _now = widget.now ?? DateTime.now;

  bool _loading = true;
  List<ManualAsset> _assets = <ManualAsset>[];
  List<GoldHolding> _gold = <GoldHolding>[];
  List<Map<String, dynamic>> _accounts = <Map<String, dynamic>>[];
  List<InstalmentPlan> _plans = <InstalmentPlan>[];
  GoldRate? _rate;
  Map<String, bool> _choices = <String, bool>{};

  late final TextEditingController _rateField = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _rateField.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final List<Map<String, dynamic>> accounts =
        await (widget.loadAccounts?.call() ??
            DatabaseService.instance.getAccounts());
    final List<InstalmentPlan> plans =
        await (widget.loadPlans?.call() ??
            DatabaseService.instance.getInstalmentPlans());
    final List<ManualAsset> assets = await _store.assets();
    final List<GoldHolding> gold = await _store.gold();
    final GoldRate? rate = await _store.goldRate();
    final Map<String, bool> choices = await _store.zakatChoices();
    if (!mounted) return;
    setState(() {
      _accounts = accounts;
      _plans = plans;
      _assets = assets;
      _gold = gold;
      _rate = rate;
      _choices = choices;
      if (rate != null && _rateField.text.isEmpty) {
        _rateField.text = rate.perGram24.toStringAsFixed(0);
      }
      _loading = false;
    });
  }

  Future<void> _saveRate() async {
    final double? value = double.tryParse(_rateField.text.trim());
    if (value == null || value <= 0) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('اكتب سعر أكبر من صفر للجرام عيار 24.')),
        );
      return;
    }
    await _store.saveGoldRate(value, now: _now());
    await _load();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text('السعر اتحفظ بتاريخ ${dateLabel(_now())}.')),
      );
  }

  Future<void> _toggle(ZakatLine line, bool included) async {
    await _store.setZakatChoice(line.key, included);
    await _load();
  }

  WealthBreakdown get _breakdown => computeWealth(
    accounts: _accounts,
    plans: _plans,
    manualAssets: _assets,
    gold: _gold,
    rate: _rate,
  );

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('حاسبة الزكاة')),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _buildBody(context),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    final ZakatResult result = computeZakat(
      breakdown: _breakdown,
      choices: _choices,
      rate: _rate,
    );
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 28),
      children: <Widget>[
        WealthCard(
          children: <Widget>[
            Text(
              'سعر جرام الذهب عيار 24',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: AppColors.secondaryText(context),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _rate == null
                  ? 'اكتب السعر اللي تعرفه. التطبيق مابيجيبش أسعار من النت، '
                        'فالرقم ده بتاعك إنت.'
                  : 'آخر سعر كتبته: ${formatMoney(_rate!.perGram24)} — '
                        'كتبته يوم ${dateLabel(_rate!.enteredAt)}.',
              key: const Key('zakat-rate-note'),
              style: TextStyle(
                fontSize: 12,
                color: AppColors.secondaryText(context),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    key: const Key('zakat-rate-field'),
                    controller: _rateField,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    textDirection: TextDirection.ltr,
                    decoration: const InputDecoration(
                      labelText: 'سعر الجرام عيار 24',
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                FilledButton(
                  key: const Key('zakat-rate-save'),
                  onPressed: _saveRate,
                  child: const Text('احفظ'),
                ),
              ],
            ),
          ],
        ),
        WealthCard(
          children: <Widget>[
            Row(
              children: <Widget>[
                const Icon(AppIcons.handsPraying, size: 18),
                const SizedBox(width: 8),
                Text(
                  'النصاب',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: AppColors.secondaryText(context),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            if (result.nisab == null)
              const Text(
                'محتاج سعر الجرام الأول عشان النصاب يتحسب.',
                key: Key('zakat-nisab-missing'),
                style: TextStyle(fontSize: 13),
              )
            else ...<Widget>[
              MoneyText(
                formatMoney(result.nisab!),
                key: const Key('zakat-nisab'),
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '85 جرام ذهب عيار 24 × سعرك (${formatMoney(result.rate!.perGram24)})',
                style: TextStyle(
                  fontSize: 11,
                  color: AppColors.secondaryText(context),
                ),
              ),
            ],
          ],
        ),
        const WealthSectionTitle('الوعاء'),
        WealthCard(
          padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
          children: <Widget>[
            for (final ZakatLine line in result.lines)
              SwitchListTile(
                key: Key('zakat-toggle-${line.key}'),
                value: line.included,
                onChanged: (bool value) => _toggle(line, value),
                dense: true,
                title: Text(line.label, style: const TextStyle(fontSize: 13)),
                subtitle: line.missingRate
                    ? const Text(
                        'محتاج سعر جرام',
                        style: TextStyle(fontSize: 11),
                      )
                    : Text(
                        line.defaultIncluded
                            ? 'داخل الوعاء'
                            : 'بره الوعاء — عقار سكن أو أصل مش معروف',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.secondaryText(context),
                        ),
                      ),
                secondary: MoneyText(
                  formatMoney(line.amount, decimals: false),
                  style: const TextStyle(fontSize: 13),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 6),
              child: Text(
                'الفلوس في الحسابات والذهب والأسهم والشهادات بتدخل الوعاء. '
                'العقار و«أخرى» بره لحد ما تشيلها بنفسك.',
                style: TextStyle(
                  fontSize: 11,
                  color: AppColors.secondaryText(context),
                ),
              ),
            ),
          ],
        ),
        WealthCard(
          children: <Widget>[
            Text(
              'اللي داخل الوعاء',
              style: TextStyle(
                fontSize: 12,
                color: AppColors.secondaryText(context),
              ),
            ),
            const SizedBox(height: 4),
            MoneyText(
              formatMoney(result.eligibleTotal),
              key: const Key('zakat-eligible'),
              style: const TextStyle(fontSize: 16),
            ),
            const Divider(height: 20),
            if (result.missingRate)
              const Text(
                'الزكاة محتاجة سعر جرام تكتبه فوق.',
                key: Key('zakat-need-rate'),
                style: TextStyle(fontSize: 13),
              )
            else if (!result.aboveNisab)
              Text(
                'أموالك أقل من النصاب، مفيش زكاة عليك النهاردة.',
                key: const Key('zakat-below-nisab'),
                style: const TextStyle(fontSize: 13),
              )
            else ...<Widget>[
              Text(
                'الزكاة 2.5٪ من ${formatMoney(result.eligibleTotal, decimals: false)}',
                style: const TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 4),
              MoneyText(
                formatMoney(result.due),
                key: const Key('zakat-due'),
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
            const SizedBox(height: 10),
            Text(
              'الحسبة دي على أرقامك إنت، ومش فتوى. لو الأرقام ناقصة (ذهب '
              'مش مسجّل، فلوس في مكان تاني) الحسبة هتطلع أقل من الحقيقة.',
              style: TextStyle(
                fontSize: 11,
                color: AppColors.secondaryText(context),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
