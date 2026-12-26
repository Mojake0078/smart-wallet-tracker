/// شاشة التقارير: فترة تختارها، وأرقام تشوفها قبل ما تولّد أي ملف، وبعدين
/// PDF أو إكسل.
///
/// القاعدة اللي الشاشة ماشية عليها: التقرير بيتولّد من الأرقام اللي على
/// الشاشة نفسها (`OraPeriodReport`)، والفترة الفاضية مابتولّدش ملف فاضي —
/// بتقول «مفيش حركات في الفترة دي» وخلاص.
library;

import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../app_colors.dart';
import '../../app_icons.dart';
import '../../app_info.dart' show appVersion;
import '../../money_format.dart';
import '../data/data_source.dart';
import '../data/export.dart';
import '../data/file_save.dart';
import '../data/labels.dart';
import '../data/pdf.dart';
import '../data/period.dart';
import '../data/report_files.dart';
import '../data/report_model.dart';

class OraReportsPage extends StatefulWidget {
  const OraReportsPage({
    super.key,
    this.load,
    this.saveFile,
    this.now,
    this.buildPdf,
  });

  /// تحميل الحركات والحسابات. الافتراضي من قاعدة التطبيق.
  final Future<OraData> Function()? load;

  /// حفظ الملف. الافتراضي منتقي النظام.
  final OraFileSaver? saveFile;

  /// ساعة ثابتة في الاختبار.
  final DateTime? now;

  /// توليد PDF. الافتراضي الرسم الحقيقي؛ الاختبار بيحقن نسخة ترجّع بايتات
  /// معروفة عشان يتحقق من المسار من غير رندر.
  final Future<Uint8List> Function(OraPeriodReport report)? buildPdf;

  @override
  State<OraReportsPage> createState() => _OraReportsPageState();
}

class _OraReportsPageState extends State<OraReportsPage> {
  late final DateTime _now;
  late OraPeriod _period;
  OraPeriodPreset _preset = OraPeriodPreset.thisMonth;
  OraData _data = const OraData.empty();
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _now = widget.now ?? DateTime.now();
    _period = oraPeriodFor(_preset, _now);
    _load();
  }

  Future<void> _load() async {
    final Future<OraData> Function() loader = widget.load ?? loadOraData;
    try {
      final OraData data = await loader();
      if (!mounted) return;
      setState(() {
        _data = data;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _loading = false);
      _snack('تعذّر تحميل الحركات. جرّب تفتح الشاشة تاني.');
    }
  }

  OraPeriodReport get _report =>
      buildOraPeriodReport(_data.transactions, _data.accounts, _period);

  void _pickPreset(OraPeriodPreset preset) {
    setState(() {
      _preset = preset;
      if (preset != OraPeriodPreset.custom) {
        _period = oraPeriodFor(preset, _now);
      }
    });
  }

  Future<void> _pickDate({required bool start}) async {
    final DateTime initial = start ? _period.start : _period.lastDay;
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(_now.year + 1, 12, 31),
      helpText: start ? 'أول يوم في الفترة' : 'آخر يوم في الفترة',
    );
    if (picked == null || !mounted) return;
    setState(() {
      _preset = OraPeriodPreset.custom;
      _period = start
          ? OraPeriod(
              DateTime(picked.year, picked.month, picked.day),
              _period.endExclusive,
            )
          : OraPeriod(
              _period.start,
              DateTime(picked.year, picked.month, picked.day + 1),
            );
      if (!_period.endExclusive.isAfter(_period.start)) {
        _period = OraPeriod(
          _period.start,
          DateTime(
            _period.start.year,
            _period.start.month,
            _period.start.day + 1,
          ),
        );
      }
    });
  }

  Future<void> _savePdf() async {
    final OraPeriodReport report = _report;
    if (report.isEmpty) {
      _snack('مفيش حركات في الفترة دي، فمفيش تقرير يتعمل.');
      return;
    }
    setState(() => _busy = true);
    try {
      final Future<Uint8List> Function(OraPeriodReport) build =
          widget.buildPdf ??
          (OraPeriodReport value) => buildOraReportPdf(
            value,
            appVersion: appVersion.label,
            generatedAt: DateTime.now(),
          );
      final Uint8List bytes = await build(report);
      if (bytes.isEmpty) {
        _snack('الملف طلع فاضي، فمش هيتحفظ.');
        return;
      }
      await _deliver(
        OraFileRequest(
          fileName: oraExportFileName(
            prefix: 'ora-report',
            extension: 'pdf',
            when: DateTime.now(),
          ),
          bytes: bytes,
          mimeType: 'application/pdf',
          dialogTitle: 'احفظ تقرير الفترة',
          shareSubject: 'تقرير ${report.period.labelAr}',
        ),
        countText: oraCountLabel(
          report.transactionCount,
          'حركة',
          'حركتين',
          'حركات',
        ),
      );
    } catch (error) {
      _snack('تعذّر تجهيز ملف PDF. جرّب تاني.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveXlsx() async {
    final OraPeriodReport report = _report;
    if (report.isEmpty) {
      _snack('مفيش حركات في الفترة دي، فمفيش تقرير يتعمل.');
      return;
    }
    setState(() => _busy = true);
    try {
      final Uint8List bytes = buildOraReportXlsx(
        report,
        transactions: _data.transactions,
        accounts: _data.accounts,
        appVersion: appVersion.label,
        generatedAt: DateTime.now(),
      );
      if (bytes.isEmpty) {
        _snack('الملف طلع فاضي، فمش هيتحفظ.');
        return;
      }
      await _deliver(
        OraFileRequest(
          fileName: oraExportFileName(
            prefix: 'ora-report',
            extension: 'xlsx',
            when: DateTime.now(),
          ),
          bytes: bytes,
          mimeType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
          dialogTitle: 'احفظ تقرير الفترة',
          shareSubject: 'تقرير ${report.period.labelAr}',
        ),
        countText: oraCountLabel(
          report.transactionCount,
          'حركة',
          'حركتين',
          'حركات',
        ),
      );
    } catch (error) {
      _snack('تعذّر تجهيز ملف إكسل. جرّب تاني.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deliver(
    OraFileRequest request, {
    required String countText,
  }) async {
    final OraFileSaver saver = widget.saveFile ?? saveOraFile;
    final OraSaveResult result = await saver(request);
    if (!mounted) return;
    switch (result) {
      case OraSaveResult.saved:
        _snack('خرج $countText في «${request.fileName}». التطبيق مابعتش حاجة.');
        break;
      case OraSaveResult.cancelled:
        break;
      case OraSaveResult.failed:
        _snack('مقدرتش أحفظ الملف. جرّب تاني.');
        break;
    }
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final OraPeriodReport report = _report;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('تقارير PDF وإكسل')),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                children: <Widget>[
                  _periodCard(context),
                  const SizedBox(height: 12),
                  _previewCard(context, report),
                  const SizedBox(height: 12),
                  _actionsCard(context, report),
                  const SizedBox(height: 12),
                  _notesCard(context, report),
                ],
              ),
      ),
    );
  }

  Widget _periodCard(BuildContext context) {
    final Color muted = AppColors.secondaryText(context);
    return _card(context, <Widget>[
      const Text(
        'الفترة',
        style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
      ),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: <Widget>[
          for (final OraPeriodPreset preset in OraPeriodPreset.values)
            ChoiceChip(
              key: Key('ora-reports-period-${preset.name}'),
              label: Text(preset.labelAr),
              selected: _preset == preset,
              onSelected: (_) => _pickPreset(preset),
            ),
        ],
      ),
      const SizedBox(height: 10),
      Row(
        children: <Widget>[
          Expanded(
            child: OutlinedButton(
              key: const Key('ora-reports-start-date'),
              onPressed: () => _pickDate(start: true),
              child: Text('من ${oraDateAr(_period.start)}'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton(
              key: const Key('ora-reports-end-date'),
              onPressed: () => _pickDate(start: false),
              child: Text('إلى ${oraDateAr(_period.lastDay)}'),
            ),
          ),
        ],
      ),
      const SizedBox(height: 6),
      Text(
        oraDaysLabel(_period.dayCount),
        key: const Key('ora-reports-days'),
        style: TextStyle(fontSize: 11, color: muted),
      ),
    ]);
  }

  Widget _previewCard(BuildContext context, OraPeriodReport report) {
    final Color muted = AppColors.secondaryText(context);
    if (report.isEmpty) {
      return _card(context, <Widget>[
        Text(
          'مفيش حركات في الفترة دي',
          key: const Key('ora-reports-empty'),
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        Text(
          'التقرير بيتولّد من الحركات المسجّلة. اختار فترة فيها حركات، أو '
          'استورد الرسايل الأول.',
          style: TextStyle(fontSize: 12, color: muted),
        ),
      ]);
    }
    return _card(context, <Widget>[
      Row(
        children: <Widget>[
          const Expanded(
            child: Text(
              'الأرقام',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
            ),
          ),
          Text(
            oraCountLabel(report.transactionCount, 'حركة', 'حركتين', 'حركات'),
            style: TextStyle(fontSize: 11, color: muted),
          ),
        ],
      ),
      const SizedBox(height: 10),
      _totalRow(context, 'الدخل', report.income),
      _totalRow(context, 'المصروف', report.expenseGross),
      _totalRow(context, 'الاسترداد', report.refund),
      const Divider(height: 18),
      _totalRow(context, 'الصافي', report.net, bold: true),
      if (report.categories.isNotEmpty) ...<Widget>[
        const SizedBox(height: 12),
        Text('أكبر التصنيفات', style: TextStyle(fontSize: 12, color: muted)),
        const SizedBox(height: 6),
        for (final OraReportLine line in report.categories.take(4))
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    line.label,
                    style: const TextStyle(fontSize: 12),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text(
                  '${line.sharePercent}%',
                  style: TextStyle(fontSize: 11, color: muted),
                ),
                const SizedBox(width: 10),
                MoneyText(
                  oraMoney(line.amount, withCurrency: false),
                  style: const TextStyle(fontSize: 12),
                ),
              ],
            ),
          ),
      ],
      if (report.hasNoMoney) ...<Widget>[
        const SizedBox(height: 6),
        Text(
          'الفترة فيها حركات بس كلها تحويلات بين حساباتك، فمفيش دخل ولا مصروف.',
          key: const Key('ora-reports-no-money'),
          style: TextStyle(fontSize: 11, color: muted),
        ),
      ],
    ]);
  }

  Widget _totalRow(
    BuildContext context,
    String label,
    double value, {
    bool bold = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: bold ? FontWeight.bold : FontWeight.w400,
              ),
            ),
          ),
          MoneyText(
            oraMoney(value),
            style: TextStyle(
              fontSize: 13,
              fontWeight: bold ? FontWeight.bold : FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }

  Widget _actionsCard(BuildContext context, OraPeriodReport report) {
    final Color muted = AppColors.secondaryText(context);
    final bool enabled = !_busy && !report.isEmpty;
    return _card(context, <Widget>[
      Row(
        children: <Widget>[
          Expanded(
            child: FilledButton.icon(
              key: const Key('ora-reports-save-pdf'),
              onPressed: enabled ? _savePdf : null,
              icon: const Icon(AppIcons.fileText, size: 18),
              label: const Text('احفظ PDF'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: FilledButton.tonalIcon(
              key: const Key('ora-reports-save-xlsx'),
              onPressed: enabled ? _saveXlsx : null,
              icon: const Icon(AppIcons.squaresFour, size: 18),
              label: const Text('احفظ إكسل'),
            ),
          ),
        ],
      ),
      const SizedBox(height: 8),
      Text(
        _busy
            ? 'بيتجهّز الملف…'
            : 'الملف بيتحفظ على جهازك، والتطبيق مابيرفعهوش.',
        style: TextStyle(fontSize: 11, color: muted),
      ),
    ]);
  }

  Widget _notesCard(BuildContext context, OraPeriodReport report) {
    final Color muted = AppColors.secondaryText(context);
    return _card(context, <Widget>[
      const Text(
        'قبل ما تبعت التقرير',
        style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
      ),
      const SizedBox(height: 6),
      for (final String unknown in report.unknowns)
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Text(
            '• $unknown',
            style: TextStyle(fontSize: 11, color: muted),
          ),
        ),
      const SizedBox(height: 4),
      Text(
        'ملف PDF صفحات مصوّرة بالخط نفسه، فشكله مضمون ومش بيتقص. النص جواه '
        'مش بيتحدد بالماوس؛ لو محتاج أرقام تتجمّع أو تتنسخ، خد ملف إكسل.',
        key: const Key('ora-reports-pdf-note'),
        style: TextStyle(fontSize: 11, color: muted),
      ),
    ]);
  }

  Widget _card(BuildContext context, List<Widget> children) => Container(
    padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
    decoration: BoxDecoration(
      color: Theme.of(context).cardColor,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(
        color: AppColors.secondaryText(context).withValues(alpha: 0.18),
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    ),
  );
}
