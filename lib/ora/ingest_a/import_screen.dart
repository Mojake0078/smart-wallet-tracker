// استيراد كشف حساب: CSV بمعاينة وتأكيد، وPDF وصورة بالسبب المكتوب.
//
// الملف ده بيقرا الملف، بيوري كل سطر بحالته (هيتسجل / مش هيتسجل وليه)، وبيسجل
// اللي المستخدم أكّده بس. PDF والصور مش مدعومة لحد الآن، والسبب مكتوب على
// الشاشة نفسها بدل ما الزرار يفضل يدوس وميحصلش حاجة.
library;

import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../app_colors.dart';
import '../../app_icons.dart';
import '../../categories.dart';
import '../../money_format.dart';
import 'ingest_a_ui.dart';
import 'pasted_message.dart';
import 'ledger_writer.dart';
import 'offline_queue.dart';
import 'queue_location.dart';
import 'statement_csv.dart';
import '../../arabic_plural.dart';

/// ملف اتقرا من الجهاز.
class OraPickedFile {
  const OraPickedFile({required this.name, required this.text});

  final String name;
  final String text;
}

/// اختيار ملف CSV من الجهاز.
Future<OraPickedFile?> pickStatementFile() async {
  final FilePickerResult? result = await FilePicker.platform.pickFiles(
    type: FileType.custom,
    allowedExtensions: <String>['csv', 'txt'],
    withData: true,
  );
  if (result == null || result.files.isEmpty) return null;
  final PlatformFile file = result.files.first;
  final List<int>? bytes = file.bytes;
  if (bytes == null) return null;
  return OraPickedFile(
    name: file.name,
    text: utf8.decode(bytes, allowMalformed: true),
  );
}

class OraStatementImportScreen extends StatefulWidget {
  const OraStatementImportScreen({
    super.key,
    this.pickFile,
    this.ledger,
    this.queue,
    this.now,
    this.isOnline,
  });

  final Future<OraPickedFile?> Function()? pickFile;
  final OraLedger? ledger;
  final OfflineEntryQueue? queue;
  final DateTime Function()? now;
  final Future<bool> Function()? isOnline;

  @override
  State<OraStatementImportScreen> createState() =>
      _OraStatementImportScreenState();
}

class _OraStatementImportScreenState extends State<OraStatementImportScreen> {
  String _direction = 'auto';
  OraPickedFile? _file;
  StatementReading? _reading;
  bool _busy = false;
  String? _resultText;

  DateTime get _now => (widget.now ?? DateTime.now)();

  Future<void> _choose() async {
    final Future<OraPickedFile?> Function() picker =
        widget.pickFile ?? pickStatementFile;
    OraPickedFile? file;
    try {
      file = await picker();
    } catch (_) {
      file = null;
    }
    if (!mounted) return;
    if (file == null) {
      setState(() => _resultText = 'ما اختارتش ملف. جرّب تاني.');
      return;
    }
    setState(() {
      _file = file;
      _resultText = null;
      _reading = readStatementCsv(file!.text, direction: _direction);
    });
  }

  void _setDirection(String direction) {
    if (_direction == direction) return;
    setState(() {
      _direction = direction;
      final OraPickedFile? file = _file;
      if (file != null) {
        _reading = readStatementCsv(file.text, direction: direction);
      }
    });
  }

  String _lineLabel(StatementLine line) => 'سطر ${line.lineNumber}';

  String _dateText(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  Future<void> _save() async {
    final StatementReading? reading = _reading;
    if (reading == null) return;
    final List<StatementLine> ready = reading.ready;
    if (ready.isEmpty) {
      setState(() => _resultText = 'مفيش سطور جاهزة للتسجيل في الملف ده.');
      return;
    }
    setState(() => _busy = true);

    final OfflineEntryQueue queue = widget.queue ??
        OfflineEntryQueue(
          directory: oraQueueDirectory,
          now: widget.now ?? DateTime.now,
        );
    final OraLedger ledger = widget.ledger ?? const DatabaseLedger();
    final bool online = await (widget.isOnline ?? _alwaysOnline)();

    int saved = 0;
    int duplicates = 0;
    int queued = 0;
    int failed = 0;
    for (final StatementLine line in ready) {
      final DateTime now = _now;
      final AppCategory category = categoryById(
        categoryIdForText(line.description, line.type),
      );
      final LedgerEntry entry = LedgerEntry(
        title: line.description.trim().isEmpty
            ? category.label
            : line.description.trim(),
        type: line.type,
        amount: line.amount!,
        categoryId: category.id,
        date: DateTime(line.date!.year, line.date!.month, line.date!.day,
            now.hour, now.minute),
        rawText: line.description,
        sourceLabel: 'csv',
        dedupeKey: 'ora-ingest-a|csv|${_file?.name ?? ''}|${line.lineNumber}|'
            '${line.amount!.toStringAsFixed(2)}|${_dateText(line.date!)}',
      );
      final QueuedEntry queuedEntry = await queue.add(entry.toJson());
      if (!online) {
        queued++;
        continue;
      }
      try {
        final LedgerResult result = await ledger.write(entry);
        if (result.saved) {
          saved++;
          await queue.remove(queuedEntry.id);
        } else if (result.duplicate) {
          duplicates++;
          await queue.remove(queuedEntry.id);
        } else {
          failed++;
        }
      } catch (_) {
        failed++;
      }
    }

    if (!mounted) return;
    setState(() {
      _busy = false;
      _resultText = _summary(saved, duplicates, queued, failed);
    });
  }

  Future<bool> _alwaysOnline() async => true;

  String _summary(int saved, int duplicates, int queued, int failed) {
    final List<String> parts = <String>[
      if (saved > 0) 'اتسجل $saved',
      if (duplicates > 0) '$duplicates كانوا متسجلين قبل كده',
      if (queued > 0) '$queued اتحفظوا في الإدخالات المنتظرة',
      if (failed > 0) '$failed ما اتسجلوش',
    ];
    if (parts.isEmpty) return 'مفيش حاجة اتسجلت.';
    return '${parts.join('، ')}.';
  }

  @override
  Widget build(BuildContext context) {
    final StatementReading? reading = _reading;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('استيراد كشف حساب'), centerTitle: true),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: <Widget>[
            OraSectionTitle('الملف'),
            OraCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    'اختار كشف حساب من ملف CSV، وفيه تاريخ ومبلغ ووصف. '
                    'بنقرا الملف كله ونوريك كل سطر قبل ما يتسجل أي حاجة.',
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.5,
                      color: AppColors.secondaryText(context),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 46,
                    child: FilledButton.icon(
                      key: const Key('ora-import-pick'),
                      onPressed: _busy ? null : _choose,
                      icon: const Icon(AppIcons.fileText, size: 18),
                      label: const Text('اختار ملف CSV'),
                    ),
                  ),
                  if (_file != null) ...<Widget>[
                    const SizedBox(height: 10),
                    OraFactRow('الملف', _file!.name),
                  ],
                ],
              ),
            ),
            OraSectionTitle('الأرقام دي إيه'),
            // اختيار واحد من تلاتة، مش تلات أزرار جنب بعض: صف واحد لكل
            // خيار جوه كارت واحد، والعلامة بتقول المختار فين.
            OraCard(
              child: Column(
                children: <Widget>[
                  for (final MapEntry<String, String> option
                      in const <String, String>{
                    'auto': 'السالب مصروف والموجب دخل',
                    'debit': 'كل الأرقام مصاريف',
                    'credit': 'كل الأرقام دخل',
                  }.entries)
                    RadioListTile<String>(
                      key: Key('ora-import-direction-${option.key}'),
                      value: option.key,
                      groupValue: _direction,
                      onChanged: _busy
                          ? null
                          : (String? picked) {
                              if (picked != null) _setDirection(picked);
                            },
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(option.value,
                          style: const TextStyle(fontSize: 13)),
                    ),
                ],
              ),
            ),
            if (reading != null) ...<Widget>[
              OraSectionTitle('المعاينة'),
              OraCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    OraFactRow('هيتسجل', _linesText(reading.readyCount)),
                    OraFactRow(
                      'مش هيتسجل',
                      _linesText(reading.skippedCount),
                    ),
                    OraFactRow(
                      'مجموع اللي هيتسجل',
                      formatMoney(reading.readyTotal),
                    ),
                  ],
                ),
              ),
              for (final String note in reading.notes) OraReasonBox(note),
              if (reading.fileReason != null)
                OraReasonBox(reading.fileReason!,
                    tone: OraReasonTone.problem),
              const SizedBox(height: 8),
              for (final StatementLine line in reading.lines)
                _lineTile(context, line),
              const SizedBox(height: 12),
              SizedBox(
                height: 48,
                child: FilledButton.icon(
                  key: const Key('ora-import-save'),
                  onPressed: _busy || reading.ready.isEmpty ? null : _save,
                  icon: _busy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(AppIcons.checkCircle, size: 18),
                  label: Text(_busy
                      ? 'بيتسجل...'
                      : 'سجّل ${reading.readyCount} حركة'),
                ),
              ),
            ],
            if (_resultText != null)
              OraReasonBox(
                _resultText!,
                tone: OraReasonTone.note,
              ),
            OraSectionTitle('صيغ لسه مش مدعومة'),
            _unsupported(
              context,
              icon: AppIcons.fileText,
              title: 'PDF',
              reason: 'قراية PDF محتاجة مكتبة تقرا نصوص الملفات، ودي حاجة بنسأل '
                  'قبل ما نضيفها. حوّل الكشف لـCSV من تطبيق بنكك واستورده هنا.',
            ),
            _unsupported(
              context,
              icon: AppIcons.house,
              title: 'صورة الكشف',
              reason: 'قراية صورة محتاجة قارئ نصوص على الجهاز، ودي كمان بنسأل '
                  'قبل ما نضيفها.',
            ),
          ],
        ),
      ),
    );
  }

  Widget _lineTile(BuildContext context, StatementLine line) {
    final bool ok = line.ok;
    final Color color = ok
        ? AppColors.secondaryText(context)
        : (Theme.of(context).brightness == Brightness.dark
            ? const Color(0xFFF87171)
            : const Color(0xFFB91C1C));
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 56,
            child: Text(
              _lineLabel(line),
              style: TextStyle(fontSize: 11, color: color),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  ok
                      ? (line.description.isEmpty
                          ? 'من غير وصف'
                          : line.description)
                      : (line.issue ?? ''),
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.4,
                    color: ok ? null : color,
                  ),
                ),
                if (ok)
                  Text(
                    '${_dateText(line.date!)} · ${line.type == 'credit' ? 'دخل' : 'مصروف'}',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.secondaryText(context),
                    ),
                  ),
              ],
            ),
          ),
          if (ok)
            MoneyText(
              formatMoney(line.amount!, withCurrency: false),
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: line.type == 'credit'
                    ? AppColors.credit(context)
                    : AppColors.debit(context),
              ),
            ),
        ],
      ),
    );
  }

  Widget _unsupported(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String reason,
  }) {
    return Opacity(
      opacity: 0.75,
      child: OraCard(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(icon),
          title: Text(title),
          subtitle: Text(
            reason,
            style: const TextStyle(fontSize: 11, height: 1.5),
          ),
        ),
      ),
    );
  }
}

/// «4 سطور» / «سطر واحد» / «سطرين» / «12 سطر» — صيغة المعدود الصح.
String _linesText(int lines) => arabicPlural(
      lines,
      one: 'سطر واحد',
      two: 'سطرين',
      few: '$lines سطور',
      many: '$lines سطر',
    );
