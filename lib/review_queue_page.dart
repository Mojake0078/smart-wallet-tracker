// شاشة «رسايل محتاجة مراجعة».
//
// بتعرض الرسايل اللي المحلّل رفضها بنصها الكامل، الأحدث الأول، وكل واحدة
// منها ليها طريقين: تتسجل معاملة بإيد المستخدم، أو تتشال بسبب. الرسالة
// المعروضة هنا هي نص الرسالة زي ما وصل — الشاشة ما بتعدّلش حاجة فيه،
// والمعاملة اللي بتتعمل بتاخده زي ما هو في عمود raw_sms.
import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'bank_directory.dart';
import 'app_icons.dart';
import 'categories.dart';
import 'arabic_plural.dart';
import 'design_tokens.dart';
import 'message_text.dart';
import 'money_format.dart';
import 'review_queue.dart';

/// معاملة المستخدم بناها من رسالة، قبل ما تتكتب في قاعدة البيانات.
class ReviewTransactionDraft {
  const ReviewTransactionDraft({
    required this.reviewId,
    required this.title,
    required this.type,
    required this.amount,
    required this.category,
    required this.date,
    this.accountId,
    this.accountIds = const <int>[],
  });

  final int reviewId;
  final String title;
  final String type;
  final double amount;
  final String category;
  final DateTime date;
  final int? accountId;

  /// الحسابات اللي المستخدم اختارها للرسالة دي. واحد أو أكتر: الرسالة اللي
  /// بتطابق أكتر من حساب بيقرر هو، والمبلغ بيتطبّق على كل حساب اختاره.
  final List<int> accountIds;
}

class ReviewQueuePage extends StatefulWidget {
  const ReviewQueuePage({
    super.key,
    required this.load,
    required this.dismiss,
    required this.createTransaction,
    required this.createTransactionOnAccounts,
    required this.loadAccounts,
    required this.matchAccounts,
    this.loadIgnored,
    this.loadPossibleDuplicates,
    this.loadDuplicateLabels,
  });

  final Future<List<ReviewMessage>> Function() load;
  final Future<void> Function(int id, String reason) dismiss;
  final Future<int> Function(ReviewTransactionDraft draft) createTransaction;

  /// نفس التسجيل لكن على كل حساب اختاره المستخدم. بيرجع عدد الصفوف اللي
  /// اتسجلت.
  final Future<int> Function(ReviewTransactionDraft draft)
      createTransactionOnAccounts;
  final Future<List<Map<String, dynamic>>> Function() loadAccounts;

  /// الحسابات اللي الرسالة دي بتطابقها. لو أكتر من واحد، الشاشة بتعرضهم
  /// كلهم باختيار متعدد بدل ما تختار لوحدها.
  final Future<List<Map<String, dynamic>>> Function(
      String sender, String body) matchAccounts;

  /// الرسايل اللي اتحفظت كنسخة ومش محتاجة شغل (حالة `ignored`). اختياري:
  /// الشاشة اللي ما بتمررش الدالة دي مابتوريش القسم خالص.
  final Future<List<ReviewMessage>> Function()? loadIgnored;

  /// الرسايل اللي شبه مكررة ومستنية قراره. اختياري برضه.
  final Future<List<ReviewMessage>> Function()? loadPossibleDuplicates;

  /// وصف المعاملة اللي الرسالة دي شبه مكررة ليها، لكل صف (المتجر والمبلغ).
  final Future<Map<int, String>> Function()? loadDuplicateLabels;

  @override
  State<ReviewQueuePage> createState() => _ReviewQueuePageState();
}

class _ReviewQueuePageState extends State<ReviewQueuePage> {
  late Future<List<ReviewMessage>> _messages = widget.load();
  late Future<List<ReviewMessage>> _ignored =
      widget.loadIgnored?.call() ?? Future<List<ReviewMessage>>.value(
          const <ReviewMessage>[]);
  late Future<List<ReviewMessage>> _possibleDuplicates =
      widget.loadPossibleDuplicates?.call() ??
          Future<List<ReviewMessage>>.value(const <ReviewMessage>[]);
  late Future<Map<int, String>> _duplicateLabels =
      widget.loadDuplicateLabels?.call() ??
          Future<Map<int, String>>.value(const <int, String>{});
  bool _busy = false;

  void _refresh() => setState(() {
        _messages = widget.load();
        _ignored = widget.loadIgnored?.call() ??
            Future<List<ReviewMessage>>.value(const <ReviewMessage>[]);
        _possibleDuplicates = widget.loadPossibleDuplicates?.call() ??
            Future<List<ReviewMessage>>.value(const <ReviewMessage>[]);
        _duplicateLabels = widget.loadDuplicateLabels?.call() ??
            Future<Map<int, String>>.value(const <int, String>{});
      });

  /// «ممكن تكون مكررة»: رسالة شبه اللي قبلها، محفوظة ومستنية قراره.
  ///
  /// مش معاملة ومش داخلة في أي مجموع. القرار بيده: يسجلها حركة تانية (اتنين
  /// قهوة بنفس السعر) أو يشيلها كإشعار مكرر. الاتنين من نفس مسار القايمة.
  Widget _possibleDuplicateSection(BuildContext context) {
    if (widget.loadPossibleDuplicates == null) return const SizedBox.shrink();
    return FutureBuilder<List<ReviewMessage>>(
      future: _possibleDuplicates,
      builder: (BuildContext context,
          AsyncSnapshot<List<ReviewMessage>> snapshot) {
        final List<ReviewMessage> rows =
            snapshot.data ?? const <ReviewMessage>[];
        if (rows.isEmpty) return const SizedBox.shrink();
        return FutureBuilder<Map<int, String>>(
          future: _duplicateLabels,
          builder:
              (BuildContext context, AsyncSnapshot<Map<int, String>> labels) {
            final Map<int, String> resolved =
                labels.data ?? const <int, String>{};
            return Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'ممكن تكون مكررة (${rows.length})',
                    key: const Key('review-duplicate-header'),
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'مش متحسبة في أي مجموع لحد ما تقرر.',
                    style: TextStyle(
                        fontSize: 11, color: AppColors.secondaryText(context)),
                  ),
                  const SizedBox(height: 8),
                  for (final ReviewMessage message in rows)
                    Container(
                      key: Key('review-duplicate-${message.id}'),
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(AppRadius.card),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: Text(
                                  message.sender.isEmpty
                                      ? 'مرسل غير معروف'
                                      : message.sender,
                                  style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold),
                                ),
                              ),
                              Text(
                                _dateText(message.receivedAt),
                                textDirection: TextDirection.ltr,
                                style: TextStyle(
                                    fontSize: 11,
                                    color: AppColors.secondaryText(context)),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(message.body,
                              style: const TextStyle(fontSize: 12)),
                          if (resolved[message.id] != null) ...<Widget>[
                            const SizedBox(height: 6),
                            Text(
                              'ممكن تكون مكررة لـ: ${resolved[message.id]}',
                              key: Key('review-duplicate-of-${message.id}'),
                              style: TextStyle(
                                  fontSize: 11,
                                  color: AppColors.secondaryText(context)),
                            ),
                          ],
                          Row(
                            children: <Widget>[
                              TextButton(
                                key: Key('review-duplicate-keep-${message.id}'),
                                onPressed: _busy
                                    ? null
                                    : () => _createTransaction(message),
                                child: const Text('سجّلها حركة تانية'),
                              ),
                              TextButton(
                                key: Key('review-duplicate-drop-${message.id}'),
                                onPressed:
                                    _busy ? null : () => _dismiss(message),
                                child: const Text('مكررة'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  /// القسم المطوي: الرسايل اللي اتحفظت ومش محتاجة شغل.
  ///
  /// من غير القسم ده النسخة موجودة في القاعدة وبس: مش في القايمة اللي
  /// بيشتغل عليها، ومش باينة في أي مكان تاني. القسم بيقول عددها، ويفتح
  /// باللي عايز يشوفها، ومابيزحمش القايمة الأساسية.
  Widget _ignoredSection(BuildContext context) {
    if (widget.loadIgnored == null) return const SizedBox.shrink();
    return FutureBuilder<List<ReviewMessage>>(
      future: _ignored,
      builder: (BuildContext context,
          AsyncSnapshot<List<ReviewMessage>> snapshot) {
        final List<ReviewMessage> rows =
            snapshot.data ?? const <ReviewMessage>[];
        if (rows.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          child: Container(
            key: const Key('review-ignored-section'),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(AppRadius.card),
            ),
            child: ExpansionTile(
              shape: const Border(),
              leading: Icon(Icons.inventory_2_outlined,
                  size: 20, color: AppColors.secondaryText(context)),
              title: Text(
                '${arabicCounted(rows.length, one: 'رسالة محفوظة', two: 'رسالتان محفوظتان', few: 'رسائل محفوظة', many: 'رسالة محفوظة')} من غير ما تظهر في القايمة',
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
              ),
              subtitle: Text(
                'اتحفظت كنسخة ومش محتاجة شغل منك.',
                style: TextStyle(
                    fontSize: 11, color: AppColors.secondaryText(context)),
              ),
              children: <Widget>[
                for (final ReviewMessage message in rows)
                  ListTile(
                    key: Key('review-ignored-${message.id}'),
                    dense: true,
                    title: Text(
                      message.sender.isEmpty
                          ? 'مرسل غير معروف'
                          : message.sender,
                      style: const TextStyle(fontSize: 12.5),
                    ),
                    subtitle: Text(
                      message.body,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 11,
                          color: AppColors.secondaryText(context)),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _notify(String message) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));

  String _dateText(DateTime? at) {
    if (at == null) return 'وقت غير معروف';
    final DateTime local = at.toLocal();
    String two(int value) => value.toString().padLeft(2, '0');
    return '${two(local.day)}/${two(local.month)}/${local.year} · '
        '${two(local.hour)}:${two(local.minute)}';
  }

  String _accountLabel(Map<String, dynamic> account) {
    final String kind = switch (account['account_type']) {
      'credit_card' => 'بطاقة ائتمان',
      'debit_card' => 'بطاقة خصم',
      'wallet' => 'محفظة',
      _ => 'حساب بنكي',
    };
    return '${bankDisplayName(account['bank_name'] as String)} • '
        '${account['last4']} ($kind)';
  }

  Future<void> _dismiss(ReviewMessage message) async {
    if (_busy) return;
    final String? reason = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerLow,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (BuildContext context) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 20, 20, 6),
                child: Text('ليه بتشيل الرسالة؟',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                child: Text('السبب بيتحفظ مع الرسالة، والرسالة ما ترجعش تاني.',
                    style: TextStyle(
                        fontSize: 11,
                        color: AppColors.secondaryText(context))),
              ),
              for (final String reason in kDismissReasons)
                ListTile(
                  key: Key('review-dismiss-reason-$reason'),
                  title: Text(reason),
                  onTap: () => Navigator.of(context).pop(reason),
                ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
    if (reason == null || !mounted) return;
    setState(() => _busy = true);
    try {
      await widget.dismiss(message.id, reason);
      if (!mounted) return;
      _refresh();
      _notify('الرسالة اتشالت.');
    } catch (_) {
      if (mounted) _notify('ما قدرناش نشيل الرسالة. جرّب تاني.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _createTransaction(ReviewMessage message) async {
    if (_busy) return;
    final ReviewPrefill prefill =
        prefillFromReviewMessage(message.body, receivedAt: message.receivedAt);
    final List<Map<String, dynamic>> accounts;
    try {
      accounts = await widget.loadAccounts();
    } catch (_) {
      if (mounted) _notify('ما قدرناش نقرا الحسابات. جرّب تاني.');
      return;
    }
    if (!mounted) return;

    List<Map<String, dynamic>> candidates = <Map<String, dynamic>>[];
    try {
      candidates = await widget.matchAccounts(message.sender, message.body);
    } catch (_) {
      candidates = <Map<String, dynamic>>[];
    }
    if (!mounted) return;

    final ReviewTransactionDraft? draft =
        await showDialog<ReviewTransactionDraft>(
      context: context,
      builder: (BuildContext context) => _ReviewDraftDialog(
        message: message,
        prefill: prefill,
        accounts: accounts,
        candidates: candidates,
        accountLabel: _accountLabel,
      ),
    );
    if (draft == null || !mounted) return;
    setState(() => _busy = true);
    try {
      if (draft.accountIds.length > 1) {
        final int rows = await widget.createTransactionOnAccounts(draft);
        if (!mounted) return;
        _refresh();
        _notify(rows > 1
            ? 'الرسالة اتسجلت على $rows حسابات.'
            : 'المعاملة اتسجلت.');
      } else {
        await widget.createTransaction(draft);
        if (!mounted) return;
        _refresh();
        _notify('المعاملة اتسجلت.');
      }
    } catch (_) {
      if (mounted) _notify('التسجيل ماكملش. جرّب تاني.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('مراجعة الرسائل', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800))),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Container(
              key: const Key('review-reassurance'),
              margin: const EdgeInsets.fromLTRB(20, 12, 20, 4),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: DesignTokens.of(context).reviewSurface,
                borderRadius: BorderRadius.circular(AppRadius.row),
                border: Border.all(
                    color: DesignTokens.of(context).reviewBorder),
              ),
              child: Row(
                children: <Widget>[
                  Icon(AppIcons.shieldCheck,
                      size: 20, color: DesignTokens.of(context).gold),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'مش هنحفظ حاجة قبل تأكيدك. كل رسالة هنا محتاجة قرارك.',
                      style:
                          TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
            _possibleDuplicateSection(context),
            _ignoredSection(context),
            Expanded(
              child: FutureBuilder<List<ReviewMessage>>(
          future: _messages,
          builder: (BuildContext context,
              AsyncSnapshot<List<ReviewMessage>> result) {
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
            final List<ReviewMessage> messages = result.data!
                .where((ReviewMessage m) => m.status == ReviewStatus.pending)
                .toList();
            if (messages.isEmpty) {
              return Center(child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
                  Icon(AppIcons.shieldCheck, size: 44, color: DesignTokens.of(context).gold),
                  const SizedBox(height: 12),
                  const Text('مفيش رسايل محتاجة مراجعة.', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  Text('كله تمام، ومش هنحفظ حاجة قبل تأكيدك.',
                      style: TextStyle(fontSize: 12.5, color: AppColors.secondaryText(context))),
                ]),
              ));
            }
            return ListView.builder(
              cacheExtent: 1400,
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              itemCount: messages.length,
              itemBuilder: (BuildContext context, int index) {
                final ReviewMessage message = messages[index];
                final ReviewPrefill prefill = prefillFromReviewMessage(message.body, receivedAt: message.receivedAt);
                final DesignTokens tokens = DesignTokens.of(context);
                Widget field(String label, String value, IconData icon) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      child: Row(children: <Widget>[
                        Container(width: 34, height: 34,
                            decoration: BoxDecoration(color: tokens.reviewSurface, borderRadius: BorderRadius.circular(10)),
                            child: Icon(icon, size: 17, color: tokens.gold)),
                        const SizedBox(width: 10),
                        Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: AppColors.secondaryText(context)))),
                        const SizedBox(width: 12),
                        Expanded(child: Text(value, textAlign: TextAlign.end, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700))),
                      ]),
                    );
                return Container(
                  key: Key('review-row-${message.id}'),
                  margin: const EdgeInsets.only(bottom: 14),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(AppRadius.card),
                    border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(children: <Widget>[
                        Flexible(child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(color: tokens.reviewSurface, borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: tokens.reviewBorder.withValues(alpha: 0.55))),
                          child: Row(mainAxisSize: MainAxisSize.min, children: <Widget>[
                            Icon(AppIcons.warning, size: 14, color: tokens.gold),
                            const SizedBox(width: 5),
                            Flexible(child: Text(prefill.last4 == null ? 'حساب غير معروف' : 'محتاجة تأكيدك',
                                maxLines: 1, overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: tokens.gold))),
                          ]),
                        )),
                        const SizedBox(width: 8),
                        Flexible(child: Text('رسالة ${index + 1} من ${messages.length}',
                            maxLines: 1, overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11.5, color: AppColors.secondaryText(context)))),
                      ]),
                      const SizedBox(height: 10),
                      ClipRRect(borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(value: messages.isEmpty ? 0 : (index + 1) / messages.length, minHeight: 6,
                            backgroundColor: tokens.chartGrid, valueColor: AlwaysStoppedAnimation<Color>(AppColors.credit(context)))),
                      const SizedBox(height: 14),
                      Row(children: <Widget>[
                        Expanded(child: Text(message.sender.isEmpty ? 'مرسل غير معروف' : message.sender,
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold))),
                        Flexible(child: Text(_dateText(message.receivedAt), textDirection: TextDirection.ltr,
                            maxLines: 1, overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11, color: AppColors.secondaryText(context)))),
                      ]),
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(color: tokens.reviewSurface, borderRadius: BorderRadius.circular(AppRadius.row)),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
                          Row(children: <Widget>[
                            Icon(AppIcons.envelopeSimple, size: 16, color: tokens.gold),
                            const SizedBox(width: 6),
                            const Text('نص الرسالة', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                          ]),
                          const SizedBox(height: 8),
                          MessageBodyText(message.body, key: Key('review-body-${message.id}'),
                              selectable: true, style: const TextStyle(fontSize: 14, height: 1.7, fontWeight: FontWeight.w600)),
                        ]),
                      ),
                      const SizedBox(height: 8),
                      field('المبلغ', prefill.amount == null ? 'غير مؤكد' : formatMoney(prefill.amount!), AppIcons.wallet),
                      const Divider(height: 1),
                      field('النوع', prefill.type == 'credit' ? 'دخل' : 'مصروف', Icons.trending_down),
                      const Divider(height: 1),
                      field('الحساب', prefill.last4 == null ? 'غير مؤكد' : '•••• ${prefill.last4}', AppIcons.bank),
                      const SizedBox(height: 14),
                      SizedBox(width: double.infinity, height: 52, child: FilledButton.icon(
                        key: Key('review-create-${message.id}'),
                        onPressed: _busy ? null : () => _createTransaction(message),
                        icon: const Icon(Icons.check, size: 19),
                        label: const Text('تأكيد وحفظ', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                      )),
                      const SizedBox(height: 8),
                      SizedBox(width: double.infinity, height: 48, child: OutlinedButton.icon(
                        onPressed: _busy ? null : () => _createTransaction(message),
                        icon: const Icon(Icons.edit_outlined, size: 17),
                        label: const Text('تعديل'),
                      )),
                      Center(child: TextButton(
                        key: Key('review-dismiss-${message.id}'),
                        onPressed: _busy ? null : () => _dismiss(message),
                        child: const Text('تجاهل'),
                      )),
                    ],
                  ),
                );
              },
            );
          },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// نموذج التسجيل: كل خانة بتبدأ من النص، وكل خانة المستخدم يقدر يغيّرها.
class _ReviewDraftDialog extends StatefulWidget {
  const _ReviewDraftDialog({
    required this.message,
    required this.prefill,
    required this.accounts,
    required this.candidates,
    required this.accountLabel,
  });

  final ReviewMessage message;
  final ReviewPrefill prefill;
  final List<Map<String, dynamic>> accounts;

  /// الحسابات اللي الرسالة بتطابقها. اتنين أو أكتر معناها اختيار متعدد.
  final List<Map<String, dynamic>> candidates;
  final String Function(Map<String, dynamic> account) accountLabel;

  @override
  State<_ReviewDraftDialog> createState() => _ReviewDraftDialogState();
}

class _ReviewDraftDialogState extends State<_ReviewDraftDialog> {
  late final TextEditingController _amount = TextEditingController(
    text: widget.prefill.amount == null
        ? ''
        : formatMoney(widget.prefill.amount!, withCurrency: false),
  );
  late final TextEditingController _title = TextEditingController(
      text: widget.prefill.title ??
          (widget.message.sender.isEmpty
              ? 'رسالة محتاجة مراجعة'
              : 'رسالة من ${widget.message.sender}'));
  late String _type = widget.prefill.type ?? 'debit';
  late DateTime _date = widget.prefill.date ?? DateTime.now();
  late int? _accountId = _initialAccount();
  late final Set<int> _selected = <int>{
    if (_accountId != null) _accountId!,
  };
  late String _category = _defaultCategory(_type);
  String? _error;

  int? _initialAccount() {
    final String? last4 = widget.prefill.last4;
    if (last4 == null) return null;
    for (final Map<String, dynamic> account in widget.accounts) {
      if ('${account['last4']}'.trim() == last4) return account['id'] as int;
    }
    return null;
  }

  double? _currentAmount() {
    final String raw = _amount.text.replaceAll(RegExp(r'[,،\s]'), '').trim();
    final double? value = double.tryParse(raw);
    return value != null && value > 0 ? value : null;
  }

  /// اللي هيحصل لكل حساب اختاره، بلغته: مخصوم منه أو مضاف له.
  String _effectText(double? amount) {
    if (amount == null) return 'اكتب المبلغ عشان تشوف اللي هيحصل';
    final String money = formatMoney(amount);
    switch (_type) {
      case 'credit':
        return 'هيتضاف له $money';
      case 'transfer':
        return 'مش هيتحرك رصيده';
      default:
        return 'هيتخصم منه $money';
    }
  }

  /// الحسابات اللي الرسالة بتطابقها، باختيار متعدد. المستخدم هو اللي بيقرر،
  /// وجنب كل حساب اللي هيحصل له، وقبل ما يأكد بيشوف إن اختيار اتنين معناه إن
  /// المبلغ هيتحسب مرتين في إجمالي الشهر.
  Widget _multiAccountSection({double? amount}) {
    final double? total = amount == null ? null : amount * _selected.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          'الحسابات اللي الرسالة بتطابقها',
          style: TextStyle(
            fontSize: 12,
            color: AppColors.secondaryText(context),
          ),
        ),
        for (final Map<String, dynamic> account in widget.candidates)
          CheckboxListTile(
            key: Key('review-account-${account['id']}'),
            value: _selected.contains(account['id'] as int),
            contentPadding: EdgeInsets.zero,
            dense: true,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(widget.accountLabel(account),
                overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)),
            subtitle: Text(_effectText(amount),
                style: TextStyle(
                  fontSize: 11.5,
                  color: AppColors.secondaryText(context),
                )),
            onChanged: (bool? checked) => setState(() {
              final int id = account['id'] as int;
              if (checked ?? false) {
                _selected.add(id);
              } else {
                _selected.remove(id);
              }
              _accountId = _selected.isEmpty ? null : _selected.first;
            }),
          ),
        if (_selected.length > 1 && total != null)
          Padding(
            padding: const EdgeInsets.only(top: 2, bottom: 8),
            child: Text(
              'المبلغ هيتحسب ${_selected.length} مرات في إجمالي الشهر: ${formatMoney(total)}.',
              key: const Key('review-multi-warning'),
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: AppColors.debit(context),
              ),
            ),
          ),
      ],
    );
  }

  String _defaultCategory(String type) {
    final CategoryKind kind =
        type == 'credit' ? CategoryKind.income : CategoryKind.expense;
    for (final AppCategory category in kAllCategories) {
      if (category.kind == kind) return category.id;
    }
    return 'other';
  }

  @override
  void dispose() {
    _amount.dispose();
    _title.dispose();
    super.dispose();
  }

  String _dateText(DateTime date) {
    String two(int value) => value.toString().padLeft(2, '0');
    return '${two(date.day)}/${two(date.month)}/${date.year}';
  }

  Future<void> _pickDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (picked != null && mounted) setState(() => _date = picked);
  }

  void _save() {
    final double? amount = double.tryParse(
        _amount.text.replaceAll(RegExp(r'[,،\s]'), '').trim());
    if (amount == null || amount <= 0) {
      setState(() => _error = 'اكتب مبلغ أكبر من صفر');
      return;
    }
    final String title = _title.text.trim();
    if (title.isEmpty) {
      setState(() => _error = 'اكتب اسم للمعاملة');
      return;
    }
    Navigator.of(context).pop(ReviewTransactionDraft(
      reviewId: widget.message.id,
      title: title,
      type: _type,
      amount: amount,
      category: _category,
      date: _date,
      accountId: _accountId,
      accountIds: _selected.toList(),
    ));
  }

  Widget _typeButton(String value, String label) {
    final bool selected = _type == value;
    final VoidCallback onPressed = () => setState(() {
          _type = value;
          _category = _defaultCategory(value);
        });
    final Widget child = Text(label);
    return selected
        ? FilledButton(
            key: Key('review-type-$value'), onPressed: onPressed, child: child)
        : OutlinedButton(
            key: Key('review-type-$value'), onPressed: onPressed, child: child);
  }

  @override
  Widget build(BuildContext context) {
    final List<AppCategory> categories = <AppCategory>[
      for (final AppCategory category in kAllCategories)
        if (category.kind ==
            (_type == 'credit' ? CategoryKind.income : CategoryKind.expense))
          category,
    ];
    return Directionality(
      textDirection: TextDirection.rtl,
      child: AlertDialog(
        title: const Text('تسجيل معاملة من الرسالة'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              // زرارين بدل SegmentedButton: التاني بيحجز مساحة علامة
              // الاختيار وبيفيض في عرض النموذج على شاشة 411.
              Row(
                children: <Widget>[
                  Expanded(
                    child: _typeButton('debit', 'مصروف'),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _typeButton('credit', 'دخل'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('review-amount'),
                controller: _amount,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'المبلغ',
                  suffixText: 'ج.م',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                key: const Key('review-title'),
                controller: _title,
                decoration: const InputDecoration(labelText: 'الاسم'),
              ),
              const SizedBox(height: 8),
              ListTile(
                key: const Key('review-date'),
                contentPadding: EdgeInsets.zero,
                title: const Text('التاريخ'),
                subtitle: Text(_dateText(_date)),
                trailing: const Icon(Icons.calendar_today, size: 18),
                onTap: _pickDate,
              ),
              if (widget.candidates.length >= 2)
                _multiAccountSection(amount: _currentAmount())
              else
                DropdownButtonFormField<int?>(
                  key: const Key('review-account'),
                  isExpanded: true,
                  value: _accountId,
                  decoration: const InputDecoration(labelText: 'الحساب'),
                  items: <DropdownMenuItem<int?>>[
                    const DropdownMenuItem<int?>(
                        value: null, child: Text('من غير حساب')),
                    for (final Map<String, dynamic> account in widget.accounts)
                      DropdownMenuItem<int?>(
                        value: account['id'] as int,
                        child: Text(widget.accountLabel(account),
                            overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (int? value) => setState(() {
                    _accountId = value;
                    _selected
                      ..clear()
                      ..addAll(value == null ? <int>[] : <int>[value]);
                  }),
                ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                key: const Key('review-category'),
                isExpanded: true,
                value: categories.any((AppCategory c) => c.id == _category)
                    ? _category
                    : null,
                decoration: const InputDecoration(labelText: 'التصنيف'),
                items: <DropdownMenuItem<String>>[
                  for (final AppCategory category in categories)
                    DropdownMenuItem<String>(
                      value: category.id,
                      child: Text(category.nameAr,
                          overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (String? value) {
                  if (value != null) setState(() => _category = value);
                },
              ),
              if (_error != null) ...<Widget>[
                const SizedBox(height: 10),
                Text(_error!,
                    style: TextStyle(color: AppColors.debit(context))),
              ],
            ],
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            key: const Key('review-save'),
            onPressed: _save,
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
  }
}
