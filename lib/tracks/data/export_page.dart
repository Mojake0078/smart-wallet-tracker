/// تصدير الحركات: CSV وExcel، كل الحركات أو فترة تختارها.
///
/// ده مش تصدير الرسايل الخام اللي في الإعدادات: ده اللي خرج من الرسايل —
/// التاريخ والمبلغ والتصنيف والحساب — عشان المستخدم يفتحه في إكسل ويجمعه،
/// أو يبعته لمحاسب.
library;

import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../app_colors.dart';
import '../../app_icons.dart';
import '../data/data_source.dart';
import '../data/export.dart';
import '../data/file_save.dart';
import '../data/labels.dart';
import '../data/period.dart';
import '../data/xlsx.dart';

class OraExportPage extends StatefulWidget {
  const OraExportPage({super.key, this.load, this.saveFile, this.now});

  final Future<OraData> Function()? load;
  final OraFileSaver? saveFile;
  final DateTime? now;

  @override
  State<OraExportPage> createState() => _OraExportPageState();
}

class _OraExportPageState extends State<OraExportPage> {
  late final DateTime _now;
  OraData _data = const OraData.empty();
  bool _loading = true;
  bool _busy = false;

  /// «كل الحركات» هو الافتراضي: التصدير غالباً بيتعمل مرة، والمستخدم عايز
  /// كل اللي عنده، مش شهر واحد.
  bool _allTransactions = true;
  OraPeriodPreset _preset = OraPeriodPreset.thisMonth;
  late OraPeriod _period;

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

  OraPeriod? get _scope {
    if (_allTransactions) {
      final List<DateTime> stamps = <DateTime>[
        for (final Map<String, dynamic> tx in _data.transactions)
          if (oraWhenOf(tx) != null) oraWhenOf(tx)!,
      ];
      if (stamps.isEmpty) return null;
      return oraAllTimePeriod(stamps, _now);
    }
    return _period;
  }

  List<List<Object?>> get _rows =>
      oraTransactionRows(_data.transactions, _data.accounts, period: _scope);

  int get _rowCount => _rows.isEmpty ? 0 : _rows.length - 1;

  Future<void> _export({required bool csv}) async {
    if (_rowCount == 0) {
      _snack('مفيش حركات تتصدّر في النطاق ده.');
      return;
    }
    setState(() => _busy = true);
    try {
      final Uint8List bytes;
      final String extension;
      final String mime;
      if (csv) {
        bytes = Uint8List.fromList(oraUtf8Bytes(buildOraCsv(_rows)));
        extension = 'csv';
        mime = 'text/csv';
      } else {
        bytes = buildOraXlsx(<OraXlsxSheet>[oraTransactionsSheet(_rows)]);
        extension = 'xlsx';
        mime =
            'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
      }
      final OraFileSaver saver = widget.saveFile ?? saveOraFile;
      final OraFileRequest request = OraFileRequest(
        fileName: oraExportFileName(
          prefix: 'ora-transactions',
          extension: extension,
          when: DateTime.now(),
        ),
        bytes: bytes,
        mimeType: mime,
        dialogTitle: 'احفظ ملف الحركات',
        shareSubject: 'تصدير الحركات',
      );
      final OraSaveResult result = await saver(request);
      if (!mounted) return;
      if (result == OraSaveResult.saved) {
        _snack(
          'خرج ${oraCountLabel(_rowCount, 'حركة', 'حركتين', 'حركات')} في '
          '«${request.fileName}». التطبيق مابعتش حاجة.',
        );
      } else if (result == OraSaveResult.failed) {
        _snack('مقدرتش أحفظ الملف. جرّب تاني.');
      }
    } catch (error) {
      _snack('تعذّر تجهيز الملف. جرّب تاني.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final Color muted = AppColors.secondaryText(context);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('تصدير البيانات')),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
                    decoration: BoxDecoration(
                      color: Theme.of(context).cardColor,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: muted.withValues(alpha: 0.18)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Text(
                          'النطاق',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: <Widget>[
                            ChoiceChip(
                              key: const Key('ora-export-scope-all'),
                              label: const Text('كل الحركات'),
                              selected: _allTransactions,
                              onSelected: (_) =>
                                  setState(() => _allTransactions = true),
                            ),
                            for (final OraPeriodPreset preset
                                in OraPeriodPreset.values)
                              if (preset != OraPeriodPreset.custom)
                                ChoiceChip(
                                  key: Key('ora-export-scope-${preset.name}'),
                                  label: Text(preset.labelAr),
                                  selected:
                                      !_allTransactions && _preset == preset,
                                  onSelected: (_) => setState(() {
                                    _allTransactions = false;
                                    _preset = preset;
                                    _period = oraPeriodFor(preset, _now);
                                  }),
                                ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          _allTransactions
                              ? 'كل الحركات المسجّلة في التطبيق.'
                              : _period.labelAr,
                          key: const Key('ora-export-scope-label'),
                          style: TextStyle(fontSize: 11, color: muted),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _rowCount == 0
                              ? 'مفيش حركات في النطاق ده، فمفيش ملف هيتولّد.'
                              : '${oraCountLabel(_rowCount, 'حركة', 'حركتين', 'حركات')} '
                                    'هتخرج في الملف، '
                                    '${oraCountLabel(kOraTransactionHeaders.length, 'عمود', 'عمودين', 'أعمدة')}.',
                          key: const Key('ora-export-count'),
                          style: const TextStyle(fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: FilledButton.icon(
                          key: const Key('ora-export-csv'),
                          onPressed: _busy || _rowCount == 0
                              ? null
                              : () => _export(csv: true),
                          icon: const Icon(AppIcons.fileText, size: 18),
                          label: const Text('CSV'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton.tonalIcon(
                          key: const Key('ora-export-xlsx'),
                          onPressed: _busy || _rowCount == 0
                              ? null
                              : () => _export(csv: false),
                          icon: const Icon(AppIcons.squaresFour, size: 18),
                          label: const Text('إكسل'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'الملف بيتحفظ على جهازك، والتطبيق مابيرفعهوش. لو محتاج نص '
                    'الرسالة زي ما وصلت، ده في «تصدير الرسايل الخام» من '
                    'الإعدادات.',
                    style: TextStyle(fontSize: 11, color: muted),
                  ),
                ],
              ),
      ),
    );
  }
}
