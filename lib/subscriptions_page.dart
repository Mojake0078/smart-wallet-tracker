// صفحة الاشتراكات: اقتراحات من السجل، وتثبيت أو رفض. مفيش اشتراك بيتعمل
// لوحده، ومفيش معاملة بتتغيّر.
import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'money_format.dart';
import 'subscriptions.dart';

class SubscriptionsPage extends StatefulWidget {
  const SubscriptionsPage({
    super.key,
    required this.suggestions,
    required this.saved,
    required this.onConfirm,
    required this.onDismiss,
    required this.onRemoveSaved,
  });

  final List<SubscriptionSuggestion> suggestions;
  final List<Map<String, dynamic>> saved;
  final Future<void> Function(SubscriptionSuggestion) onConfirm;
  final Future<void> Function(String merchantKey) onDismiss;
  final Future<void> Function(int id) onRemoveSaved;

  @override
  State<SubscriptionsPage> createState() => _SubscriptionsPageState();
}

class _SubscriptionsPageState extends State<SubscriptionsPage> {
  late List<SubscriptionSuggestion> _suggestions =
      List<SubscriptionSuggestion>.of(widget.suggestions);
  late List<Map<String, dynamic>> _saved =
      List<Map<String, dynamic>>.of(widget.saved);

  String _date(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('الاشتراكات')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            Text('مثبتة',
                style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: AppColors.secondaryText(context))),
            const SizedBox(height: 8),
            if (_saved.isEmpty)
              Text('مفيش اشتراكات مثبتة.',
                  key: const Key('subs-none-saved'),
                  style: TextStyle(
                      fontSize: 12, color: AppColors.secondaryText(context))),
            for (final Map<String, dynamic> row in _saved)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text('${row['label']}',
                              style: const TextStyle(
                                  fontSize: 13, fontWeight: FontWeight.bold)),
                          Text(
                            '${formatMoney((row['amount'] as num?)?.toDouble() ?? 0, withCurrency: false)} ج.م كل ${row['cadence_days']} يوم',
                            style: TextStyle(
                                fontSize: 11,
                                color: AppColors.secondaryText(context)),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      key: Key('subs-remove-${row['id']}'),
                      tooltip: 'شيل',
                      icon: const Icon(Icons.delete_outline, size: 18),
                      onPressed: () async {
                        await widget.onRemoveSaved(row['id'] as int);
                        setState(() => _saved = <Map<String, dynamic>>[
                              for (final Map<String, dynamic> r in _saved)
                                if (r['id'] != row['id']) r,
                            ]);
                      },
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 18),
            Text('اقتراحات من رسايلك',
                style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: AppColors.secondaryText(context))),
            const SizedBox(height: 4),
            Text(
              'الاقتراح بيظهر لما يكون فيه ${kSubscriptionMinOccurrences} خصومات على الأقل لنفس المتجر، '
              'بفواصل شهرية، وبمبلغ ثابت تقريبًا. مفيش اشتراك بيتعمل من غير موافقتك.',
              key: const Key('subs-rule'),
              style:
                  TextStyle(fontSize: 11, color: AppColors.secondaryText(context)),
            ),
            const SizedBox(height: 8),
            if (_suggestions.isEmpty)
              Text('مفيش اقتراحات دلوقتي.',
                  key: const Key('subs-none-suggested'),
                  style: TextStyle(
                      fontSize: 12, color: AppColors.secondaryText(context))),
            for (final SubscriptionSuggestion suggestion in _suggestions)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(suggestion.label,
                              key: Key('subs-suggest-${suggestion.merchantKey}'),
                              style: const TextStyle(
                                  fontSize: 13, fontWeight: FontWeight.bold)),
                        ),
                        Text(
                          '${formatMoney(suggestion.amount, withCurrency: false)} ج.م',
                          textDirection: TextDirection.ltr,
                          style: const TextStyle(fontSize: 13),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${suggestion.occurrences} خصومات · آخرها ${_date(suggestion.lastChargedAt)} · المتوقع ${_date(suggestion.nextExpectedAt)}',
                      style: TextStyle(
                          fontSize: 11, color: AppColors.secondaryText(context)),
                    ),
                    Row(
                      children: <Widget>[
                        TextButton(
                          key: Key('subs-confirm-${suggestion.merchantKey}'),
                          onPressed: () async {
                            await widget.onConfirm(suggestion);
                            setState(() => _suggestions =
                                <SubscriptionSuggestion>[
                                  for (final SubscriptionSuggestion s in _suggestions)
                                    if (s.merchantKey != suggestion.merchantKey) s,
                                ]);
                          },
                          child: const Text('ثبّت الاشتراك'),
                        ),
                        TextButton(
                          key: Key('subs-dismiss-${suggestion.merchantKey}'),
                          onPressed: () async {
                            await widget.onDismiss(suggestion.merchantKey);
                            setState(() => _suggestions =
                                <SubscriptionSuggestion>[
                                  for (final SubscriptionSuggestion s in _suggestions)
                                    if (s.merchantKey != suggestion.merchantKey) s,
                                ]);
                          },
                          child: const Text('مش اشتراك'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
