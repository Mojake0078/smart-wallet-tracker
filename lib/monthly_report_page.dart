// شاشة «التقرير الشهري»: الأرقام اللي المستخدم بيبعتها لحد، مش اللي بيقراها
// على الشاشة بس. الكارت اللي بيتشارك هو نفسه اللي على الشاشة — بيتصوّر من
// الـRepaintBoundary زي ما هو، فمفيش نسختين بيتفرّقوا مع الوقت.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:share_plus/share_plus.dart';

import 'app_colors.dart';
import 'app_icons.dart';
import 'money_format.dart';
import 'monthly_report.dart';
import 'arabic_plural.dart';

/// ساعة الشهر الافتراضي في الاختبارات. الشاشة بتقرا «النهاردة» عشان تختار
/// الشهر، فلقطة بلا ساعة مثبّتة بتتغيّر أول الشهر. الاختبارات بتثبّتها وتصفّرها.
DateTime? debugMonthlyReportNow;
/// تحت العرض ده صف التاجر بيتحول سطرين: الاسم فوق، والمبلغ والنسبة تحته.
///
/// السبب إن المبلغ ما يتقصّش: عند 320 «CARREFOUR EGYPT» + «1,240.50 م.ج»
/// + النسبة مش بيدخلوا سطر واحد، والمبلغ هو اللي كان بيتقطع.
const double kMerchantRowTwoLineBelow = 300;

class MonthlyReportPage extends StatefulWidget {
  const MonthlyReportPage({
    super.key,
    required this.load,
    this.share,
    this.now,
    this.capturePng,
  });

  /// كل المعاملات — الشاشة بتجمّع منها الشهر المختار.
  final Future<List<Map<String, dynamic>>> Function() load;

  /// حقن المشاركة في الاختبارات عشان مايتفتحش شيت حقيقي.
  final Future<void> Function(List<XFile> files, String subject)? share;

  /// الشهر الافتراضي في الاختبارات.
  final DateTime? now;

  /// تصوير الكارت لـPNG. الافتراضي بيصوّر الـRepaintBoundary نفسه اللي على
  /// الشاشة؛ الاختبار بيحقن نسخة ترجّع بايتات معروفة عشان يتحقق من الملف
  /// والمشاركة من غير الاعتماد على ترميز صورة في بيئة الاختبار.
  final Future<Uint8List?> Function(GlobalKey key)? capturePng;

  @override
  State<MonthlyReportPage> createState() => _MonthlyReportPageState();
}

class _MonthlyReportPageState extends State<MonthlyReportPage> {
  final GlobalKey _cardKey = GlobalKey();
  late DateTime _month;
  bool _arabic = true;
  bool _loading = true;
  bool _sharing = false;
  List<Map<String, dynamic>> _transactions = const <Map<String, dynamic>>[];

  @override
  void initState() {
    super.initState();
    final DateTime now = widget.now ?? DateTime.now();
    _month = DateTime(now.year, now.month);
    _loadData();
  }

  Future<void> _loadData() async {
    final List<Map<String, dynamic>> rows = await widget.load();
    if (!mounted) return;
    setState(() {
      _transactions = rows;
      _loading = false;
    });
  }

  void _shiftMonth(int delta) {
    setState(() => _month = DateTime(_month.year, _month.month + delta));
  }

  MonthlyReport get _report =>
      buildMonthlyReport(_transactions, month: _month);

  Future<void> _shareImage() async {
    setState(() => _sharing = true);
    try {
      final Future<Uint8List?> Function(GlobalKey) capture =
          widget.capturePng ?? _captureCardPng;
      final Uint8List? bytes = await capture(_cardKey);
      final Future<void> Function(List<XFile>, String) doShare =
          widget.share ?? _shareViaSystem;
      if (bytes == null) {
        // الصورة ماعملهاش: بنبعت النص بدلها بدل ما الزرار يعمل حاجة من غير
        // ما المستخدم يعرف.
        await doShare(<XFile>[],
            monthlyReportText(_report, arabic: _arabic));
        return;
      }
      final File file = await writeReportImage(
          bytes, monthlyReportFileName(_report));
      await doShare(
        <XFile>[XFile(file.path, mimeType: 'image/png')],
        _arabic ? 'تقرير الشهر — محفظتي الذكية' : 'Monthly report — Smart Wallet',
      );
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  Future<void> _shareText() async {
    final Future<void> Function(List<XFile>, String) doShare =
        widget.share ?? _shareViaSystem;
    // النص بيتشارك من غير ملف: نفس الشيت، وبيتبعت كنص عادي.
    await doShare(
      <XFile>[],
      monthlyReportText(_report, arabic: _arabic),
    );
  }

  @override
  Widget build(BuildContext context) {
    final MonthlyReport report = _report;
    return Scaffold(
      appBar: AppBar(title: const Text('التقرير الشهري')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: <Widget>[
                _monthBar(context),
                const SizedBox(height: 8),
                _languageBar(context),
                const SizedBox(height: 16),
                RepaintBoundary(
                  key: _cardKey,
                  child: MonthlyReportCard(report: report, arabic: _arabic),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 48,
                  // المشاركة إجراء ثانوي: الرقم الصافي هو اللي لازم ياخد
                  // العين، فالزرار مش أخضر مصمت زي الإجراء الأساسي.
                  child: OutlinedButton.icon(
                    key: const Key('report-share-image'),
                    onPressed: _sharing ? null : _shareImage,
                    icon: const Icon(AppIcons.cloudArrowUp, size: 18),
                    // الزرارين بيتكلموا لغة الكارت: شاشة فيها كارت إنجليزي
                    // وزرارين عربي بتتقري نص مترجم.
                    label: Text(_arabic ? 'شارك كصورة' : 'Share as image'),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 44,
                  child: TextButton.icon(
                    key: const Key('report-share-text'),
                    onPressed: _shareText,
                    icon: const Icon(AppIcons.chatCircleText, size: 18),
                    label: Text(_arabic ? 'شارك كنص' : 'Share as text'),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _monthBar(BuildContext context) {
    return Row(
      children: <Widget>[
        IconButton(
          key: const Key('report-prev-month'),
          onPressed: () => _shiftMonth(-1),
          icon: const Icon(Icons.chevron_left, size: 18),
          tooltip: 'الشهر اللي فات',
        ),
        Expanded(
          child: Center(
            child: Text(
              reportMonthLabel(_month.year, _month.month, arabic: true),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
        ),
        IconButton(
          key: const Key('report-next-month'),
          onPressed: () => _shiftMonth(1),
          icon: const Icon(Icons.chevron_right, size: 18),
          tooltip: 'الشهر اللي جاي',
        ),
      ],
    );
  }

  Widget _languageBar(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        for (final MapEntry<String, bool> option
            in <String, bool>{'عربي': true, 'English': false}.entries)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: ChoiceChip(
              key: Key('report-language-${option.value ? 'ar' : 'en'}'),
              label: Text(option.key),
              selected: _arabic == option.value,
              onSelected: (_) => setState(() => _arabic = option.value),
            ),
          ),
      ],
    );
  }
}

/// بيصوّر الكارت اللي على الشاشة نفسه (نفس الـRepaintBoundary)، مش نسخة
/// تانية منه — فاللي بيتبعت هو اللي المستخدم شايفه.
Future<Uint8List?> _captureCardPng(GlobalKey key) async {
  final RenderRepaintBoundary? boundary =
      key.currentContext?.findRenderObject() as RenderRepaintBoundary?;
  if (boundary == null) return null;
  final ui.Image image = await boundary.toImage(pixelRatio: 3);
  final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.png);
  return data?.buffer.asUint8List();
}

Future<void> _shareViaSystem(List<XFile> files, String subject) {
  if (files.isEmpty) {
    return Share.share(subject);
  }
  return Share.shareXFiles(files, subject: subject);
}

/// الكارت اللي بيتشارك. كل لونه من الثيم، ومفيش لون مكتوب بالهكس هنا.
class MonthlyReportCard extends StatelessWidget {
  const MonthlyReportCard({
    super.key,
    required this.report,
    required this.arabic,
  });

  final MonthlyReport report;
  final bool arabic;

  String _t(String ar, String en) => arabic ? ar : en;

  @override
  Widget build(BuildContext context) {
    final Color secondary = AppColors.secondaryText(context);
    return Directionality(
      textDirection: arabic ? TextDirection.rtl : TextDirection.ltr,
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: secondary.withOpacity(0.25)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              _t('محفظتي الذكية', 'Smart Wallet'),
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 2),
            Text(
              '${_t('تقرير', 'Report')} '
              '${reportMonthLabel(report.year, report.month, arabic: arabic)}',
              key: const Key('report-month-label'),
              style: TextStyle(fontSize: 12, color: secondary),
            ),
            const SizedBox(height: 18),
            _amountRow(
              context,
              label: _t('الدخل', 'Income'),
              value: report.income,
              color: AppColors.credit(context),
            ),
            const SizedBox(height: 10),
            _amountRow(
              context,
              label: _t('المصروف', 'Spent'),
              value: report.expense,
              color: AppColors.debit(context),
            ),
            if (report.refund > 0) ...<Widget>[
              const SizedBox(height: 10),
              _amountRow(
                context,
                label: _t('الاسترداد', 'Refunds'),
                value: report.refund,
                color: AppColors.credit(context),
              ),
            ],
            const SizedBox(height: 12),
            Divider(color: secondary.withOpacity(0.25), height: 1),
            const SizedBox(height: 12),
            _amountRow(
              context,
              label: _t('الصافي', 'Net'),
              value: report.net,
              color: report.net < 0
                  ? AppColors.debit(context)
                  : AppColors.credit(context),
              big: true,
            ),
            const SizedBox(height: 18),
            if (report.top.isEmpty)
              Text(
                _t('مفيش مصاريف في الشهر ده.', 'No spending this month.'),
                key: const Key('report-empty'),
                style: TextStyle(fontSize: 12, color: secondary),
              )
            else ...<Widget>[
              Text(
                _t('أكبر ${report.top.length} مصارف',
                    'Top ${report.top.length}'),
                style: TextStyle(fontSize: 12, color: secondary),
              ),
              const SizedBox(height: 10),
              for (var i = 0; i < report.top.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _topRow(context, report.top[i], i),
                ),
            ],
            const SizedBox(height: 6),
            Text(
              _t('${arabicTransactionsCount(report.transactionCount)} — من رسايل البنك على تليفونك.',
                  '${report.transactionCount} transactions — from your bank '
                      'messages on your phone.'),
              key: const Key('report-count'),
              style: TextStyle(fontSize: 11, color: secondary),
            ),
          ],
        ),
      ),
    );
  }

  Widget _amountRow(
    BuildContext context, {
    required String label,
    required double value,
    required Color color,
    bool big = false,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        // الاسم هو اللي بيتقصّر لو المساحة ضاقت. المبلغ ما يتقصّش أبداً:
        // رقم مقطوع في تقرير بيتشارك أسوأ من اسم مقطوع.
        Flexible(
          child: Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: big ? 14 : 13,
                  color: AppColors.secondaryText(context))),
        ),
        const SizedBox(width: 8),
        Text(
          reportMoney(value, arabic: arabic),
          softWrap: false,
          textAlign: TextAlign.end,
          style: TextStyle(
            fontFamily: kMoneyFontFamily,
            fontSize: big ? 22 : 15,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
      ],
    );
  }

  Widget _topRow(BuildContext context, MonthlyReportLine line, int index) {
    final Color secondary = AppColors.secondaryText(context);
    final double percent = (line.share * 100).clamp(0, 100);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        LayoutBuilder(builder: (BuildContext context, BoxConstraints c) {
          // الرقم بترتيبه اللاتيني: في سطر عربي النقطة بتقف شمال الرقم
          // فتتقري «.1» بدل «1.» — ودي كانت في صورة بتتشارك.
          final Widget indexText = Text('${index + 1}.',
              textDirection: TextDirection.ltr,
              style: TextStyle(fontSize: 12, color: secondary));
          final Widget label = Text(
            line.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12),
          );
          // المبلغ بره أي Flexible: المبلغ ما يتقصّش أبداً، والاسم هو اللي
          // بيدي المساحة لأنه الـExpanded الوحيد في السطر.
          final Widget amount = Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                reportMoney(line.amount, arabic: arabic),
                softWrap: false,
                style: TextStyle(fontSize: 12, color: secondary),
              ),
              const SizedBox(width: 6),
              // النسبة باتجاهها اللاتيني: «(%45)» في سياق عربي بتتقلب.
              Directionality(
                textDirection: TextDirection.ltr,
                child: Text(
                  '(${formatPercent(percent)})',
                  style: TextStyle(fontSize: 12, color: secondary),
                ),
              ),
            ],
          );
          // تحت العرض ده الاسم فوق والمبلغ والنسبة تحته: المبلغ يفضل كامل
          // والاسم ياخد سطره بدل ما يتقص.
          if (c.maxWidth < kMerchantRowTwoLineBelow) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(children: <Widget>[
                  indexText,
                  const SizedBox(width: 6),
                  Expanded(child: label),
                ]),
                Padding(
                  padding: const EdgeInsetsDirectional.only(start: 18),
                  child: amount,
                ),
              ],
            );
          }
          return Row(children: <Widget>[
            indexText,
            const SizedBox(width: 6),
            Expanded(child: label),
            const SizedBox(width: 8),
            amount,
          ]);
        }),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: line.share.clamp(0, 1),
            minHeight: 5,
            backgroundColor: secondary.withOpacity(0.15),
            valueColor:
                // الشريط بيقول «قد إيه» مش «فلوس خارجة»: الطول هو المعلومة،
                // فاللون محايد. الأحمر في الصف معناه اتجاه المبلغ وخلاص.
                AlwaysStoppedAnimation<Color>(secondary.withOpacity(0.45)),
          ),
        ),
      ],
    );
  }
}
