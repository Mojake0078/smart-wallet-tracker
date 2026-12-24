// شاشة المساعد: شرائح الأسئلة فوق، والشات تحت، وكل جواب من محرّك الحساب.
//
// الشاشة مابتحسبش حاجة: كل رقم جاي من `AssistantAnswer.amount` منسّق بـ
// `formatMoney`، وكل نص جاي من المحرّك. دور الشاشة إنها تعرض، ومكانش فيه
// سؤال بتكتبه بالإيد بيدخل على نفس المحرّك زي الشريحة بالظبط.
import 'package:flutter/material.dart';

import '../../app_colors.dart';
import '../../app_icons.dart';
import '../../money_format.dart';
import 'assistant_data_source.dart';
import 'assistant_engine.dart';
import 'assistant_questions.dart';

/// جواب واحد في الشات: السؤال اللي اتسأل والجواب اللي طلع.
class _Exchange {
  const _Exchange({required this.asked, required this.answer});

  final String asked;
  final AssistantAnswer answer;
}

class AssistantPage extends StatefulWidget {
  const AssistantPage({super.key, this.loadData, this.now});

  /// مصدر البيانات. التطبيق بيقرا من القاعدة، والاختبار بيدّي لقطة جاهزة.
  final Future<AssistantData> Function()? loadData;

  /// ساعة ثابتة في الاختبار. في التطبيق ساعة الجهاز.
  final DateTime? now;

  @override
  State<AssistantPage> createState() => _AssistantPageState();
}

class _AssistantPageState extends State<AssistantPage> {
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scroll = ScrollController();
  final List<_Exchange> _exchanges = <_Exchange>[];

  AssistantData? _data;
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final DateTime now = widget.now ?? DateTime.now();
    try {
      final Future<AssistantData> Function() loader = widget.loadData ??
          () => loadAssistantData(now: now);
      final AssistantData data = await loader();
      if (!mounted) return;
      setState(() {
        _data = data;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  void _add(String asked, AssistantAnswer answer) {
    setState(() => _exchanges.add(_Exchange(asked: asked, answer: answer)));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  /// سؤال من شريحة. [slot] بييجي من شرائح التجار والتصنيفات جوّه الجواب.
  void _ask(AssistantQuestionId id, {String? slot, String? asked}) {
    final AssistantData? data = _data;
    if (data == null) return;
    final String question = asked ?? questionById(id).chip;
    _add(question, answerFor(data, id, asked: question, slot: slot));
  }

  void _submit() {
    final AssistantData? data = _data;
    final String text = _controller.text.trim();
    if (data == null || text.isEmpty) return;
    _controller.clear();
    _add(text, askAssistant(data, text));
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('اسأل عن فلوسك')),
        body: Column(
          children: <Widget>[
            _suggestions(context),
            Expanded(child: _body(context)),
            _input(context),
          ],
        ),
      ),
    );
  }

  Widget _suggestions(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      key: const Key('ora-assistant-suggestions'),
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        border: Border(
          bottom: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(AppIcons.sparkle, size: 16, color: scheme.primary),
              const SizedBox(width: 6),
              const Text(
                'الأسئلة اللي بفهمها',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'بجاوب من الحركات المسجلة في التطبيق بس، من غير إنترنت ومن غير '
            'نموذج لغوي. اللي مش محسوب من حركاتك مش هتلاقيه هنا.',
            style: TextStyle(
              fontSize: 11.5,
              height: 1.45,
              color: AppColors.secondaryText(context),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final AssistantQuestion question in kAssistantQuestions)
                _chip(
                  context,
                  key: Key('ora-assistant-chip-${question.id.name}'),
                  label: question.chip,
                  onTap: () => _ask(question.id),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _chip(
    BuildContext context, {
    required Key key,
    required String label,
    required VoidCallback onTap,
  }) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return GestureDetector(
      key: key,
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 300),
          child: Text(
            label,
            softWrap: true,
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
          ),
        ),
      ),
    );
  }

  Widget _body(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_failed) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'مش قدرت أقرا حركاتك دلوقتي. اقفل الصفحة وافتحها تاني.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.secondaryText(context),
              height: 1.5,
            ),
          ),
        ),
      );
    }
    if (_exchanges.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                AppIcons.chatCircleText,
                size: 34,
                color: AppColors.secondaryText(context),
              ),
              const SizedBox(height: 10),
              Text(
                'اكتب سؤالك تحت، أو دوس على سؤال من اللي فوق.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.secondaryText(context),
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      );
    }
    return ListView.builder(
      key: const Key('ora-assistant-chat'),
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      itemCount: _exchanges.length,
      itemBuilder: (BuildContext context, int index) => _ExchangeView(
        exchange: _exchanges[index],
        onAsk: _ask,
      ),
    );
  }

  Widget _input(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLow,
          border: Border(top: BorderSide(color: scheme.outlineVariant)),
        ),
        child: Row(
          children: <Widget>[
            Expanded(
              child: TextField(
                key: const Key('ora-assistant-input'),
                controller: _controller,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _submit(),
                style: const TextStyle(fontSize: 13),
                decoration: InputDecoration(
                  hintText: 'اكتب سؤالك هنا',
                  hintStyle: TextStyle(
                    fontSize: 12.5,
                    color: AppColors.secondaryText(context),
                  ),
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              key: const Key('ora-assistant-send'),
              onPressed: _submit,
              icon: const Icon(Icons.send, size: 18),
              tooltip: 'ابعت',
            ),
          ],
        ),
      ),
    );
  }
}

/// سؤال وجوابه. الجواب مالوش رقم لو الرقم مش ممكن يتحسب، وبيلاقي السبب في
/// [AssistantAnswer.gaps] بدل ما يعرض صفر.
class _ExchangeView extends StatelessWidget {
  const _ExchangeView({required this.exchange, required this.onAsk});

  final _Exchange exchange;
  final void Function(AssistantQuestionId id, {String? slot, String? asked})
      onAsk;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final AssistantAnswer answer = exchange.answer;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: scheme.primaryContainer,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              exchange.asked,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: scheme.onPrimaryContainer,
              ),
            ),
          ),
        ),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: Container(
            key: const Key('ora-assistant-answer'),
            constraints: const BoxConstraints(maxWidth: 460),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: answer.refused || answer.gaps.isNotEmpty
                    ? scheme.outline
                    : scheme.outlineVariant,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  answer.title,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.secondaryText(context),
                  ),
                ),
                if (answer.hasAmount) ...<Widget>[
                  const SizedBox(height: 6),
                  MoneyText(
                    answer.figure!,
                    style: const TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
                if (answer.statement != null) ...<Widget>[
                  const SizedBox(height: 6),
                  Text(
                    answer.statement!,
                    style: const TextStyle(fontSize: 12.5, height: 1.5),
                  ),
                ],
                for (final String line in answer.details) ...<Widget>[
                  const SizedBox(height: 4),
                  Text(
                    line,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.45,
                      color: AppColors.secondaryText(context),
                    ),
                  ),
                ],
                for (final String gap in answer.gaps) ...<Widget>[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Icon(
                          AppIcons.info,
                          size: 14,
                          color: AppColors.secondaryText(context),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            gap,
                            style: const TextStyle(
                              fontSize: 12,
                              height: 1.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (answer.merchantChoices.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      for (final String merchant in answer.merchantChoices)
                        _MiniChoice(
                          key: Key('ora-assistant-merchant-$merchant'),
                          label: merchant,
                          onTap: () => onAsk(
                            AssistantQuestionId.spentAtMerchant,
                            slot: merchant,
                            asked: 'صرفت كام عند $merchant؟',
                          ),
                        ),
                    ],
                  ),
                ],
                if (answer.categoryChoices.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      for (final String category in answer.categoryChoices)
                        _MiniChoice(
                          key: Key('ora-assistant-category-$category'),
                          label: category,
                          onTap: () => onAsk(
                            AssistantQuestionId.categoryVsLastMonth,
                            slot: category,
                            asked: 'قارن $category بالشهر اللي فات',
                          ),
                        ),
                    ],
                  ),
                ],
                if (answer.nearest.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      for (final AssistantQuestionId id in answer.nearest)
                        _MiniChoice(
                          key: Key('ora-assistant-nearest-${id.name}'),
                          label: questionById(id).chip,
                          onTap: () => onAsk(id),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 8),
                Text(
                  answer.basis,
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.45,
                    color: AppColors.secondaryText(context),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
      ],
    );
  }
}

/// شريحة صغيرة جوّه الجواب: تاجر أو تصنيف أو سؤال قريب.
class _MiniChoice extends StatelessWidget {
  const _MiniChoice({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: scheme.primary),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: scheme.primary,
          ),
        ),
      ),
    );
  }
}
