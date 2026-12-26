// شاشة ٥: البطاقة كحساب — بطاقة ائتمان واحدة، بالحد والكشف والمشتريات.
//
// المواصفة المعتمدة (قسم ٧) بترسم الشكل الممتلئ. اللي صاحب المشروع قرره بعد كده:
// الحد الكلي ويوم الكشف ويوم السداد بيكتبهم هو بنفسه، فالتلاتة حقائق قابلة
// للتعديل، ومفيش أي استنتاج من الرصيد ولا من نص الرسالة.
//
// اللي لسه مفتوح في المواصفة ومش بيتقرر هنا:
//   • ٨.١١ — الشكل اللي مفيش فيه كشف ولا تذكير ولا مشتريات. الشاشة دي بتعرض
//     «لسه مش متسجل» على القيمة الناقصة، وبتشيل الأرقام المشتقة منها بدل ما
//     تطلع صفر. بلوك الكشف والتذكير مش موجودين أصلاً لحد ما يتقرر.
//   • ٨.١٢ — زر «حوّل لتقسيط» على المشتريات. مش موجود، لأن شيت التحويل نفسه
//     لسه مش مبني، والزرار اللي مابيفتحش حاجة أسوأ من إنه مايكونش فيه.
import 'package:flutter/material.dart';

import 'instalments_page.dart' show InstTokens;
import 'money_format.dart';

/// شراء واحد على البطاقة، زي ما القايمة بتعرضه.
@immutable
class CardPurchase {
  const CardPurchase({
    required this.title,
    required this.amount,
    this.dateText,
    this.timeText,
  });

  final String title;
  final double amount;
  final String? dateText;
  final String? timeText;
}

/// اللي الشاشة بتقراه. كل رقم ممكن يكون null، ومعناها «لسه مش متسجل» مش صفر.
@immutable
class CardAccountData {
  const CardAccountData({
    required this.bankName,
    required this.last4,
    this.productName,
    this.available,
    this.creditLimit,
    this.statementDay,
    this.dueDay,
    this.purchases = const <CardPurchase>[],
  });

  final String bankName;
  final String last4;
  final String? productName;

  /// المتاح: رصيد الحساب زي ما التطبيق بيحتفظ بيه لكارت الائتمان.
  final double? available;

  /// التلاتة اللي بيكتبهم هو.
  final double? creditLimit;
  final int? statementDay;
  final int? dueDay;

  final List<CardPurchase> purchases;

  /// المستخدم = الحد − المتاح. مش بيتحسب غير لما الاتنين يكونوا معروفين.
  double? get used {
    final double? limit = creditLimit;
    final double? availableNow = available;
    if (limit == null || availableNow == null) return null;
    return (limit - availableNow).clamp(0, double.infinity);
  }

  /// نسبة الاستخدام ٠…١.
  double? get usedFraction {
    final double? usedNow = used;
    final double? limit = creditLimit;
    if (usedNow == null || limit == null || limit <= 0) return null;
    return (usedNow / limit).clamp(0.0, 1.0);
  }

  bool get hasCardSettings =>
      creditLimit != null || statementDay != null || dueDay != null;
}

/// شاشة البطاقة كحساب.
class CardAccountPage extends StatelessWidget {
  const CardAccountPage({
    super.key,
    required this.data,
    required this.onSaveSettings,
    this.dark = true,
  });

  final CardAccountData data;

  /// بيحفظ التلاتة. القيمة اللي بتوصل null معناها «امسحها، مش متسجلة».
  final Future<void> Function({
    double? creditLimit,
    int? statementDay,
    int? dueDay,
  })
  onSaveSettings;

  /// الوضع اللي الشاشة بتترسم بيه. الكارت نفسه بيفضل غامق في الاتنين.
  final bool dark;

  @override
  Widget build(BuildContext context) {
    // نفس ألوان شاشة الأقساط، من الثيم مش من بالتة ثابتة.
    InstTokens.apply(context);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: dark ? InstTokens.bg : const Color(0xFFF4F6F7),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: <Widget>[
              _topBar(context),
              const SizedBox(height: 14),
              _cardFace(),
              const SizedBox(height: 12),
              _figuresCard(context),
              const SizedBox(height: 16),
              _purchasesHeader(),
              const SizedBox(height: 10),
              if (data.purchases.isEmpty)
                _emptyPurchases()
              else
                for (final CardPurchase p in data.purchases) ...<Widget>[
                  _purchaseRow(p),
                  const SizedBox(height: 10),
                ],
              const SizedBox(height: 8),
              Text(
                'الفاتورة بتتحسب مرة واحدة لما تسددها — مش مع كل مشترى على حدة.',
                style: TextStyle(
                  fontSize: 9.5,
                  color: dark ? InstTokens.dim : const Color(0xFF6B7A80),
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- top bar

  Widget _topBar(BuildContext context) {
    return Row(
      children: <Widget>[
        GestureDetector(
          key: const Key('card-account-back'),
          onTap: () => Navigator.of(context).maybePop(),
          child: Padding(
            padding: const EdgeInsetsDirectional.only(
              end: 10,
              top: 2,
              bottom: 2,
            ),
            // في العربي «رجوع» بيشاور لليمين (ناحية بداية السطر). الأيقونة
            // دي بتتقلب لوحدها في RTL، فبنثبتها LTR عشان تشاور يمين دايماً.
            child: Icon(
              Icons.arrow_forward_ios,
              textDirection: TextDirection.ltr,
              size: 17,
              color: dark ? InstTokens.text : const Color(0xFF12262B),
            ),
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'بطاقة ${_shortBank()} الائتمانية',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: dark ? InstTokens.text : const Color(0xFF12262B),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '**** ${data.last4}',
                textDirection: TextDirection.ltr,
                style: TextStyle(
                  fontSize: 11,
                  color: dark ? InstTokens.muted : const Color(0xFF5B6B71),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _shortBank() {
    final String name = data.bankName;
    final int dash = name.lastIndexOf(' - ');
    if (dash > 0) return name.substring(dash + 3).trim();
    return name;
  }

  // -------------------------------------------------------------- card face

  Widget _cardFace() {
    final double? available = data.available;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: <Color>[Color(0xFF0A2E5C), Color(0xFF155799)],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                _shortBank(),
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              if (data.productName != null) ...<Widget>[
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    data.productName!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10.5,
                      color: Colors.white70,
                    ),
                  ),
                ),
              ],
              const Spacer(),
              const Icon(Icons.contactless, size: 24, color: Colors.white70),
            ],
          ),
          const SizedBox(height: 16),
          const Text(
            'الحد الائتماني المتاح',
            style: TextStyle(fontSize: 10, color: Colors.white70),
          ),
          const SizedBox(height: 2),
          Text(
            available == null ? 'لسه مش متسجل' : formatMoney(available),
            key: const Key('card-account-available'),
            style: TextStyle(
              fontSize: available == null ? 16 : 22,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            '****  ****  ****  ${data.last4}',
            textDirection: TextDirection.ltr,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------ figures card

  Widget _figuresCard(BuildContext context) {
    final double? limit = data.creditLimit;
    final double? used = data.used;
    final double? available = data.available;
    final double? fraction = data.usedFraction;
    final String unknown = 'لسه مش متسجل';

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
      decoration: BoxDecoration(
        color: dark ? InstTokens.surface : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: dark ? InstTokens.border : const Color(0xFFE1E7E9),
        ),
      ),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              _figure(
                'الحد الكلي',
                limit == null ? unknown : formatMoney(limit),
                dark ? InstTokens.text : const Color(0xFF12262B),
                keyName: 'card-account-limit',
              ),
              _figure(
                'المستخدم',
                used == null ? unknown : formatMoney(used),
                const Color(0xFF3B82F6),
                keyName: 'card-account-used',
              ),
              _figure(
                'المتاح',
                available == null ? unknown : formatMoney(available),
                InstTokens.green,
                keyName: 'card-account-available-figure',
              ),
            ],
          ),
          if (fraction != null) ...<Widget>[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: fraction,
                minHeight: 7,
                backgroundColor: const Color(0xFF3B82F6).withOpacity(0.15),
                valueColor: const AlwaysStoppedAnimation<Color>(
                  Color(0xFF3B82F6),
                ),
              ),
            ),
            const SizedBox(height: 7),
            // السطر ده على عرض ٣٦٠dp كان بيطفح ٦١ بكسل: النسبة واليومين
            // والزرار على سطر واحد. الاتنين بقوا Flexible وبيقصّوا بنقط بدل
            // ما يخرجوا بره البطاقة.
            Row(
              children: <Widget>[
                Flexible(
                  child: Text(
                    'استخدمت ${(fraction * 100).round()}% من الحد',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10,
                      color: dark ? InstTokens.dim : const Color(0xFF6B7A80),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    _daysLine(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                    style: TextStyle(
                      fontSize: 10,
                      color: dark ? InstTokens.muted : const Color(0xFF5B6B71),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                _editButton(context, keyName: 'card-account-edit-days'),
              ],
            ),
          ] else ...<Widget>[
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    // الرقم اللي فوق (المتاح) جاي من رسايل البنك ومحفوظ في
                    // الحساب، مش محسوب من الحد. لو السطر ده ماقالش كده،
                    // الشاشة بتبان متناقضة: فوق رقم وتحت «مش متسجل».
                    'المتاح فوق جاي من رسايل البنك. الحد الكلي لسه مش متسجل، '
                    'فالمستخدم والنسبة مش بيتحسبوا. اكتبه وأنت اللي بتحدده.',
                    key: const Key('card-account-limit-missing'),
                    style: TextStyle(
                      fontSize: 10,
                      height: 1.4,
                      color: dark ? InstTokens.dim : const Color(0xFF6B7A80),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                _editButton(context, keyName: 'card-account-edit-limit'),
              ],
            ),
          ],
        ],
      ),
    );
  }

  String _daysLine() {
    final String statement = data.statementDay == null
        ? 'يوم الكشف لسه مش متسجل'
        : 'يوم الكشف ${data.statementDay}';
    final String due = data.dueDay == null
        ? 'يوم السداد لسه مش متسجل'
        : 'يوم السداد ${data.dueDay}';
    return '$statement • $due';
  }

  Widget _figure(
    String label,
    String value,
    Color color, {
    required String keyName,
  }) {
    return Expanded(
      child: Column(
        children: <Widget>[
          Text(
            label,
            style: TextStyle(
              fontSize: 9.5,
              color: dark ? InstTokens.muted : const Color(0xFF5B6B71),
            ),
          ),
          const SizedBox(height: 3),
          // الرقم بيفضل على سطر واحد: لو أطول من التلت بتاعه بيصغر شوية،
          // مش بينزل «ج.م» على سطر تاني.
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              key: Key(keyName),
              maxLines: 1,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _editButton(BuildContext context, {required String keyName}) {
    return GestureDetector(
      key: Key(keyName),
      onTap: () => _openEditor(context),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: InstTokens.green.withOpacity(0.14),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: InstTokens.green.withOpacity(0.5)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(Icons.edit_outlined, size: 11, color: InstTokens.green),
            SizedBox(width: 3),
            Text(
              'عدّل',
              style: TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
                color: InstTokens.green,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // -------------------------------------------------------------- purchases

  Widget _purchasesHeader() {
    return Row(
      children: <Widget>[
        Text(
          'مشتريات على البطاقة',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: dark ? InstTokens.text : const Color(0xFF12262B),
          ),
        ),
        const Spacer(),
        Text(
          '${data.purchases.length}',
          style: TextStyle(
            fontSize: 11,
            color: dark ? InstTokens.muted : const Color(0xFF5B6B71),
          ),
        ),
      ],
    );
  }

  Widget _emptyPurchases() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: dark ? InstTokens.surface : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: dark ? InstTokens.border : const Color(0xFFE1E7E9),
        ),
      ),
      child: Text(
        'لسه مفيش مشتريات على البطاقة دي.',
        key: const Key('card-account-no-purchases'),
        style: TextStyle(
          fontSize: 10.5,
          color: dark ? InstTokens.dim : const Color(0xFF6B7A80),
        ),
      ),
    );
  }

  Widget _purchaseRow(CardPurchase p) {
    final String when = <String?>[
      p.dateText,
      p.timeText,
    ].whereType<String>().where((String s) => s.isNotEmpty).join(' • ');
    return Container(
      padding: const EdgeInsets.fromLTRB(13, 10, 13, 10),
      decoration: BoxDecoration(
        color: dark ? InstTokens.surface : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: dark ? InstTokens.border : const Color(0xFFE1E7E9),
        ),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  p.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: dark ? InstTokens.text : const Color(0xFF12262B),
                  ),
                ),
                if (when.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 2),
                  Text(
                    when,
                    style: TextStyle(
                      fontSize: 9.5,
                      color: dark ? InstTokens.dim : const Color(0xFF6B7A80),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            formatMoney(p.amount),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: dark ? InstTokens.text : const Color(0xFF12262B),
            ),
          ),
        ],
      ),
    );
  }

  // ----------------------------------------------------------------- editor

  /// محرر التلاتة. الخانة الفاضية معناها «امسحها» — مش صفر.
  Future<void> _openEditor(BuildContext context) async {
    final TextEditingController limit = TextEditingController(
      text: data.creditLimit == null
          ? ''
          : '${data.creditLimit!.toStringAsFixed(0)}',
    );
    final TextEditingController statement = TextEditingController(
      text: data.statementDay == null ? '' : '${data.statementDay}',
    );
    final TextEditingController due = TextEditingController(
      text: data.dueDay == null ? '' : '${data.dueDay}',
    );
    String? error;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: InstTokens.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (BuildContext ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: StatefulBuilder(
          builder: (BuildContext ctx, StateSetter setSheet) => Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(ctx).viewInsets.bottom,
            ),
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(
                      'حد البطاقة ويومي الكشف والسداد',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: InstTokens.text,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'انت اللي بتكتبهم. سيب أي خانة فاضية لو مش عارفها.',
                      style: TextStyle(fontSize: 10, color: InstTokens.dim),
                    ),
                    const SizedBox(height: 12),
                    _field(
                      'الحد الكلي (ج.م)',
                      limit,
                      keyName: 'card-edit-limit',
                      keyboard: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                    ),
                    const SizedBox(height: 10),
                    _field(
                      'يوم الكشف (١–٣١)',
                      statement,
                      keyName: 'card-edit-statement',
                    ),
                    const SizedBox(height: 10),
                    _field('يوم السداد (١–٣١)', due, keyName: 'card-edit-due'),
                    if (error != null) ...<Widget>[
                      const SizedBox(height: 10),
                      Text(
                        error!,
                        key: const Key('card-edit-error'),
                        style: TextStyle(fontSize: 10, color: InstTokens.amber),
                      ),
                    ],
                    const SizedBox(height: 14),
                    FilledButton(
                      key: const Key('card-edit-save'),
                      style: FilledButton.styleFrom(
                        backgroundColor: InstTokens.green,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () async {
                        final double? limitValue = _parseMoney(limit.text);
                        final int? statementValue = _parseDay(statement.text);
                        final int? dueValue = _parseDay(due.text);
                        if (limit.text.trim().isNotEmpty &&
                            limitValue == null) {
                          setSheet(() => error = 'الحد لازم يكون رقم.');
                          return;
                        }
                        if (statement.text.trim().isNotEmpty &&
                            statementValue == null) {
                          setSheet(() => error = 'يوم الكشف من ١ لـ ٣١.');
                          return;
                        }
                        if (due.text.trim().isNotEmpty && dueValue == null) {
                          setSheet(() => error = 'يوم السداد من ١ لـ ٣١.');
                          return;
                        }
                        await onSaveSettings(
                          creditLimit: limitValue,
                          statementDay: statementValue,
                          dueDay: dueValue,
                        );
                        if (ctx.mounted) Navigator.of(ctx).pop();
                      },
                      child: const Text('احفظ'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _field(
    String label,
    TextEditingController controller, {
    required String keyName,
    TextInputType? keyboard,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label, style: TextStyle(fontSize: 9.5, color: InstTokens.muted)),
        const SizedBox(height: 4),
        TextField(
          key: Key(keyName),
          controller: controller,
          keyboardType: keyboard ?? TextInputType.number,
          textDirection: TextDirection.ltr,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: InstTokens.text,
          ),
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: InstTokens.surfaceAlt,
            border: OutlineInputBorder(borderSide: BorderSide.none),
            hintText: 'لسه مش متسجل',
            hintStyle: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w400,
              color: InstTokens.dim,
            ),
          ),
        ),
      ],
    );
  }

  static double? _parseMoney(String raw) {
    final String cleaned = raw.replaceAll(',', '').trim();
    if (cleaned.isEmpty) return null;
    final double? value = double.tryParse(cleaned);
    if (value == null || value <= 0) return null;
    return value;
  }

  static int? _parseDay(String raw) {
    final String cleaned = raw.trim();
    if (cleaned.isEmpty) return null;
    final int? value = int.tryParse(cleaned);
    if (value == null || value < 1 || value > 31) return null;
    return value;
  }
}
