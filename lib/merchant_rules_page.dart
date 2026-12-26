// شاشة «قواعد التصنيف»: كل اللي التطبيق اتعلمه من تعديلات المستخدم، في مكان
// واحد، وكل قاعدة ليها زرار مسح.
//
// الشاشة دي هي الضمانة إن الحاجة مش سحر: القاعدة اللي بتتطبق على الرسايل
// الجديدة بتبان هنا بنصها، ومسحها بيرجّع التصنيف التلقائي من أول رسالة جديدة.
import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'categories.dart';
import 'merchant_rules.dart';

class MerchantRulesPage extends StatefulWidget {
  const MerchantRulesPage({
    super.key,
    required this.load,
    required this.remove,
  });

  final Future<List<MerchantRule>> Function() load;
  final Future<void> Function(String key) remove;

  @override
  State<MerchantRulesPage> createState() => _MerchantRulesPageState();
}

class _MerchantRulesPageState extends State<MerchantRulesPage> {
  late Future<List<MerchantRule>> _rules = widget.load();
  bool _busy = false;

  void _refresh() => setState(() => _rules = widget.load());

  void _notify(String message) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));

  String _date(DateTime? at) {
    if (at == null) return '';
    final DateTime local = at.toLocal();
    String two(int value) => value.toString().padLeft(2, '0');
    return '${two(local.day)}/${two(local.month)}/${local.year}';
  }

  Future<void> _delete(MerchantRule rule) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.remove(rule.key);
      if (!mounted) return;
      _refresh();
      _notify('القاعدة اتشالت. الرسايل الجديدة هترجع للتصنيف التلقائي.');
    } catch (_) {
      if (mounted) _notify('ما قدرناش نشيل القاعدة. جرّب تاني.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('قواعد التصنيف')),
        body: FutureBuilder<List<MerchantRule>>(
          future: _rules,
          builder:
              (BuildContext context, AsyncSnapshot<List<MerchantRule>> result) {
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
                final List<MerchantRule> rules = result.data!;
                if (rules.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'مفيش قواعد لسه. لما تغيّر تصنيف معاملة من متجر، التطبيق '
                      'هيتعلم التصنيف ده ويسجّل بيه رسايل المتجر نفسه بعد كده.',
                      textAlign: TextAlign.center,
                    ),
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: rules.length,
                  itemBuilder: (BuildContext context, int index) {
                    final MerchantRule rule = rules[index];
                    final AppCategory category = categoryFor(rule.category);
                    return Container(
                      key: Key('rule-row-${rule.id}'),
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Theme.of(context)
                            .colorScheme
                            .surfaceContainerLow,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: <Widget>[
                          Icon(category.icon, size: 22, color: category.color),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  rule.key,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'كل رسالة من «${rule.key}» بتتصنف '
                                  '«${category.nameAr}»',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: AppColors.secondaryText(context),
                                  ),
                                ),
                                if (rule.createdAt != null)
                                  Text(
                                    'اتعلمتها ${_date(rule.createdAt)}',
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: AppColors.secondaryText(context),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          IconButton(
                            key: Key('rule-delete-${rule.id}'),
                            tooltip: 'امسح القاعدة',
                            onPressed: _busy ? null : () => _delete(rule),
                            icon: const Icon(Icons.delete_outline, size: 20),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
        ),
      ),
    );
  }
}
