/// شاشة «رسايل من مصدر مجهول» — البند 45.
///
/// بتعرض الرسايل اللي مصدرها مش معروف، وكل واحدة معاها السبب: الرقم مش معروف،
/// ولا البطاقة مش مربوطة، ولا الاتنين. المستخدم بيقرر: يأكدها فتتسجل، ولا
/// يشيلها.
///
/// والشاشة مابتسجلش حاجة لوحدها. الرسالة اللي مصدرها مش معروف بتفضل معلّقة
/// لحد ما هو يقول، لأن رسالة من رقم جديد ممكن تكون رسالة احتيال — والتسجيل
/// التلقائي بيحوّلها لمصروف حقيقي في أرقامه.
library;

import 'package:flutter/material.dart';

import '../../app_colors.dart';
import '../../app_icons.dart';
import '../../money_format.dart';
import '../../review_queue.dart';
import 'insight_pending.dart';
import 'insight_snapshot.dart';
import 'insight_ui.dart';

class InsightPendingScreen extends StatefulWidget {
  const InsightPendingScreen({
    super.key,
    required this.load,
    this.onConfirm,
    this.onDismiss,
  });

  final Future<InsightSnapshot> Function() load;

  /// تأكيد رسالة: بتتسجل معاملة. الشاشة بتمسحها من القايمة بعد ما ترجع.
  final Future<void> Function(ReviewMessage message)? onConfirm;

  /// شيل الرسالة بسبب مكتوب.
  final Future<void> Function(ReviewMessage message)? onDismiss;

  @override
  State<InsightPendingScreen> createState() => _InsightPendingScreenState();
}

class _InsightPendingScreenState extends State<InsightPendingScreen> {
  late final Future<InsightSnapshot> _snapshot = widget.load();
  final Set<int> _handled = <int>{};
  bool _busy = false;

  void _notify(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _confirm(ReviewMessage message) async {
    final Future<void> Function(ReviewMessage)? action = widget.onConfirm;
    if (action == null || _busy) return;
    setState(() => _busy = true);
    await action(message);
    if (!mounted) return;
    setState(() {
      _handled.add(message.id);
      _busy = false;
    });
    _notify('اتسجلت');
  }

  Future<void> _dismiss(ReviewMessage message) async {
    final Future<void> Function(ReviewMessage)? action = widget.onDismiss;
    if (action == null || _busy) return;
    setState(() => _busy = true);
    await action(message);
    if (!mounted) return;
    setState(() {
      _handled.add(message.id);
      _busy = false;
    });
    _notify('اتشالت من القايمة');
  }

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          appBar: AppBar(title: const Text('رسايل من مصدر مجهول')),
          body: FutureBuilder<InsightSnapshot>(
            future: _snapshot,
            builder: (BuildContext context,
                AsyncSnapshot<InsightSnapshot> async) {
              if (async.connectionState != ConnectionState.done) {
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
              return _body(context, snapshot);
            },
          ),
        ),
      );

  Widget _body(BuildContext context, InsightSnapshot snapshot) {
    final KnownSources known = knownSourcesFrom(
      accounts: snapshot.accounts,
      transactions: snapshot.transactions,
    );
    final List<InsightPendingItem> items = pendingFromUnknownSources(
      snapshot.pendingMessages,
      known,
    ).where((InsightPendingItem item) => !_handled.contains(item.message.id)).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: <Widget>[
        InsightCard(
          key: const Key('insight-pending-note'),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(AppIcons.warning,
                  size: 20, color: AppColors.debit(context)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  InsightSourceVerdict.fraudNoteAr,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.6,
                    color: AppColors.secondaryText(context),
                  ),
                ),
              ),
            ],
          ),
        ),
        const InsightNote(
          'المصادر المعروفة هي اللي عندك: الأرقام اللي بعتت قبل كده، وذيل أي '
          'حساب أو بطاقة مربوطة. أول ما تأكد رسالة من رقم جديد، الرقم بيدخل '
          'في المعروف.',
          icon: AppIcons.info,
        ),
        const InsightSectionTitle('مستنية تأكيدك'),
        if (items.isEmpty)
          const InsightEmptyState(
            key: Key('insight-pending-empty'),
            title: 'مفيش رسايل معلّقة من مصدر مجهول',
            note: 'كل الرسايل اللي وصلت جاية من رقم أو بطاقة التطبيق بيعرفها.',
            icon: AppIcons.checkCircle,
          )
        else
          for (int i = 0; i < items.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _itemCard(context, items[i], i),
            ),
      ],
    );
  }

  Widget _itemCard(BuildContext context, InsightPendingItem item, int index) {
    final Color muted = AppColors.secondaryText(context);
    final bool canAct = widget.onConfirm != null || widget.onDismiss != null;
    return InsightCard(
      key: Key('insight-pending-item-$index'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  item.message.sender.isEmpty
                      ? 'رقم مش مذكور'
                      : item.message.sender,
                  style: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w700),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (item.receivedAt != null)
                InsightChip(
                  text: insightDateTimeAr(item.receivedAt!),
                  color: muted,
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            item.reasonAr,
            key: Key('insight-pending-reason-$index'),
            style: TextStyle(fontSize: 12.5, height: 1.6, color: muted),
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              if (item.amount != null)
                MoneyText(
                  formatMoney(item.amount!),
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w700),
                )
              else
                Text(
                  'المبلغ مش مذكور في الرسالة',
                  style: TextStyle(fontSize: 11.5, color: muted),
                ),
              if (item.verdict.tail != null) ...<Widget>[
                const SizedBox(width: 8),
                InsightChip(text: 'بطاقة ${item.verdict.tail}', color: muted),
              ],
            ],
          ),
          if (canAct) ...<Widget>[
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Expanded(
                  child: FilledButton(
                    key: Key('insight-pending-confirm-$index'),
                    onPressed: _busy || widget.onConfirm == null
                        ? null
                        : () => _confirm(item.message),
                    child: const Text('أكدها'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    key: Key('insight-pending-dismiss-$index'),
                    onPressed: _busy || widget.onDismiss == null
                        ? null
                        : () => _dismiss(item.message),
                    child: const Text('مش ليها'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
