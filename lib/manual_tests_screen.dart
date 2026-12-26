// شاشة الاختبار اليدوي — أداة تطوير بس.
//
// الحراسة هنا جوه الكود مش على الزرار: kShowTestMenu ثابت وقت الترجمة، فالشاشة
// والملف ده بيتشالوا من أي بناء عادي بالكامل، ومستحيل تظهر للمستخدم العادي.
// بتتفتح بس بـ --dart-define=SHOW_TEST_MENU=true (أو في بناء تطوير).
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'app_colors.dart';
import 'build_flags.dart';
import 'manual_tests_data.dart';
import 'app_name.dart';

/// حالة الاختبار الواحد.
enum ManualTestStatus { passed, failed, skipped }

/// نتيجة اختبار: الحالة + ملاحظة قصيرة.
@immutable
class ManualTestResult {
  const ManualTestResult({required this.status, this.note = ''});

  final ManualTestStatus status;
  final String note;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'status': status.name,
    'note': note,
  };

  static ManualTestResult? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final Object? status = raw['status'];
    if (status is! String) return null;
    final ManualTestStatus? parsed = ManualTestStatus.values
        .where((ManualTestStatus s) => s.name == status)
        .cast<ManualTestStatus?>()
        .firstWhere((ManualTestStatus? s) => true, orElse: () => null);
    if (parsed == null) return null;
    return ManualTestResult(
      status: parsed,
      note: (raw['note'] ?? '').toString(),
    );
  }
}

/// حفظ النتائج في ملف JSON صغير جنب قاعدة البيانات: مفيش صلاحيات جديدة،
/// والنتايج بتفضل موجودة بعد قفل التطبيق.
class ManualTestResultsStore {
  ManualTestResultsStore({String? path}) : _overridePath = path;

  final String? _overridePath;

  static const String fileName = 'manual_test_results.json';

  Future<File> _file() async {
    final String path =
        _overridePath ?? p.join(await getDatabasesPath(), fileName);
    return File(path);
  }

  Future<Map<String, ManualTestResult>> load() async {
    try {
      final File file = await _file();
      if (!await file.exists()) return <String, ManualTestResult>{};
      final Object? decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map) return <String, ManualTestResult>{};
      final Map<String, ManualTestResult> out = <String, ManualTestResult>{};
      decoded.forEach((Object? key, Object? value) {
        final ManualTestResult? result = ManualTestResult.fromJson(value);
        if (key is String && result != null) out[key] = result;
      });
      return out;
    } catch (e) {
      debugPrint('MANUAL_TESTS_LOAD_FAILED >>> $e');
      return <String, ManualTestResult>{};
    }
  }

  Future<void> save(Map<String, ManualTestResult> results) async {
    final File file = await _file();
    final Map<String, dynamic> raw = <String, dynamic>{};
    results.forEach((String id, ManualTestResult r) => raw[id] = r.toJson());
    await file.writeAsString(jsonEncode(raw));
  }
}

/// تقرير نصي جاهز للنسخ، عشان يتبعت في رسالة واحدة.
String buildManualTestsReport(
  Map<String, ManualTestResult> results, {
  DateTime? now,
}) {
  final DateTime stamp = now ?? DateTime.now();
  int passed = 0;
  int failed = 0;
  for (final ManualTestResult r in results.values) {
    if (r.status == ManualTestStatus.passed) passed++;
    if (r.status == ManualTestStatus.failed) failed++;
  }
  final int remaining = kManualTests.length - passed - failed;
  final StringBuffer out = StringBuffer()
    ..writeln('نتائج الاختبار اليدوي — $kAppName')
    ..writeln(
      'التاريخ: ${stamp.day}/${stamp.month}/${stamp.year} '
      '${stamp.hour.toString().padLeft(2, '0')}:${stamp.minute.toString().padLeft(2, '0')}',
    )
    ..writeln(
      'عدّى: $passed · فشل: $failed · متبقي: $remaining '
      '(من ${kManualTests.length})',
    );
  final List<ManualTest> failures = kManualTests
      .where((ManualTest t) => results[t.id]?.status == ManualTestStatus.failed)
      .toList();
  if (failures.isNotEmpty) {
    out
      ..writeln('')
      ..writeln('الاختبارات الفاشلة:');
    for (final ManualTest t in failures) {
      final String note = results[t.id]!.note.trim();
      out.writeln(
        '- ${t.number} (${t.items}) ${t.title}'
        '${note.isEmpty ? '' : ' — ملاحظة: $note'}',
      );
    }
  }
  return out.toString().trimRight();
}

/// شاشة قائمة الاختبار اليدوي.
class ManualTestsScreen extends StatefulWidget {
  const ManualTestsScreen({super.key});

  @override
  State<ManualTestsScreen> createState() => _ManualTestsScreenState();
}

class _ManualTestsScreenState extends State<ManualTestsScreen> {
  final ManualTestResultsStore _store = ManualTestResultsStore();
  Map<String, ManualTestResult> _results = <String, ManualTestResult>{};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final Map<String, ManualTestResult> loaded = await _store.load();
    if (!mounted) return;
    setState(() {
      _results = loaded;
      _loading = false;
    });
  }

  Future<void> _setStatus(ManualTest test, ManualTestStatus status) async {
    final String note = _results[test.id]?.note ?? '';
    setState(() {
      if (_results[test.id]?.status == status) {
        // الضغط التاني على نفس الحالة بيلغيها ويرجّع الاختبار «متبقي».
        _results.remove(test.id);
      } else {
        _results[test.id] = ManualTestResult(status: status, note: note);
      }
    });
    await _store.save(_results);
  }

  Future<void> _editNote(ManualTest test) async {
    final TextEditingController controller = TextEditingController(
      text: _results[test.id]?.note ?? '',
    );
    final String? note = await showDialog<String>(
      context: context,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: Text('ملاحظة على ${test.number}'),
          content: TextField(
            controller: controller,
            maxLines: 3,
            decoration: const InputDecoration(
              hintText: 'اللي شفته بالظبط، أو رقم اللقطة',
              border: OutlineInputBorder(),
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('إلغاء'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, controller.text.trim()),
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
    if (note == null) return;
    final ManualTestStatus status =
        _results[test.id]?.status ?? ManualTestStatus.skipped;
    setState(() {
      _results[test.id] = ManualTestResult(status: status, note: note);
    });
    await _store.save(_results);
  }

  Future<void> _copyResults() async {
    final String report = buildManualTestsReport(_results);
    await Clipboard.setData(ClipboardData(text: report));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('النتايج اتنسخت — الصقها في رسالة واحدة.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    // الحارس الحقيقي: في أي بناء عادي الشاشة دي مش موجودة أصلاً.
    if (!kShowTestMenu) return const SizedBox.shrink();

    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final int passed = _results.values
        .where((ManualTestResult r) => r.status == ManualTestStatus.passed)
        .length;
    final int failed = _results.values
        .where((ManualTestResult r) => r.status == ManualTestStatus.failed)
        .length;
    final int remaining = kManualTests.length - passed - failed;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'الاختبار اليدوي',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
        ),
        actions: <Widget>[
          IconButton(
            tooltip: 'انسخ النتايج',
            icon: const Icon(Icons.copy_all),
            onPressed: _copyResults,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          _summaryCard(passed, failed, remaining),
          const SizedBox(height: 16),
          for (final String section in kManualTestSections) ...<Widget>[
            _sectionHeader(section, passed, failed),
            for (final ManualTest test in kManualTests.where(
              (ManualTest t) => t.section == section,
            ))
              _testCard(test),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }

  Widget _summaryCard(int passed, int failed, int remaining) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            '${kManualTests.length} اختبار — ${kManualTestSections.length} أقسام',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              _counter('عدّى', passed, AppColors.credit(context)),
              const SizedBox(width: 10),
              _counter('فشل', failed, AppColors.debit(context)),
              const SizedBox(width: 10),
              _counter('متبقي', remaining, AppColors.secondaryText(context)),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 44,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: AppColors.credit(context)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: _copyResults,
              icon: Icon(Icons.copy_all, color: AppColors.credit(context)),
              label: Text(
                'انسخ النتايج كنص',
                style: TextStyle(
                  color: AppColors.credit(context),
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _counter(String label, int value, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: color.withOpacity(0.12),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: <Widget>[
            Text(
              '$value',
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.bold,
                fontSize: 20,
              ),
            ),
            Text(
              label,
              style: TextStyle(
                color: AppColors.secondaryText(context),
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionHeader(String section, int passed, int failed) {
    final List<ManualTest> inSection = kManualTests
        .where((ManualTest t) => t.section == section)
        .toList();
    final int done = inSection
        .where(
          (ManualTest t) =>
              _results[t.id]?.status == ManualTestStatus.passed ||
              _results[t.id]?.status == ManualTestStatus.failed,
        )
        .length;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10, top: 6),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              section,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
          Text(
            '$done/${inSection.length}',
            style: TextStyle(
              color: AppColors.secondaryText(context),
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _testCard(ManualTest test) {
    final ManualTestResult? result = _results[test.id];
    final Color accent = switch (result?.status) {
      ManualTestStatus.passed => AppColors.credit(context),
      ManualTestStatus.failed => AppColors.debit(context),
      _ => AppColors.secondaryText(context),
    };
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border(
          right: BorderSide(
            color: result == null
                ? Colors.transparent
                : accent.withOpacity(0.55),
            width: 4,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: accent.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  test.number,
                  style: TextStyle(
                    color: accent,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (test.items.isNotEmpty)
                Flexible(
                  child: Text(
                    test.items,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppColors.secondaryText(context),
                      fontSize: 11,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            test.title,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
          ),
          const SizedBox(height: 8),
          _field('اعمل', test.does),
          const SizedBox(height: 6),
          _field('المتوقع', test.expected),
          const SizedBox(height: 6),
          Row(
            children: <Widget>[
              Icon(
                Icons.place_outlined,
                size: 14,
                color: AppColors.secondaryText(context),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  test.where,
                  style: TextStyle(
                    color: AppColors.secondaryText(context),
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          if (result != null && result.note.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: accent.withOpacity(0.08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                'ملاحظتك: ${result.note}',
                style: const TextStyle(fontSize: 11),
              ),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              _statusButton(test, ManualTestStatus.passed, 'عدّى'),
              const SizedBox(width: 8),
              _statusButton(test, ManualTestStatus.failed, 'فشل'),
              const SizedBox(width: 8),
              _statusButton(test, ManualTestStatus.skipped, 'مش دلوقتي'),
              const Spacer(),
              IconButton(
                tooltip: 'ملاحظة',
                padding: EdgeInsets.zero,
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints.tightFor(
                  width: 32,
                  height: 32,
                ),
                icon: Icon(
                  Icons.edit_note,
                  size: 20,
                  color: AppColors.secondaryText(context),
                ),
                onPressed: () => _editNote(test),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _field(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: TextStyle(
            color: AppColors.secondaryText(context),
            fontSize: 11,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 2),
        Text(value, style: const TextStyle(fontSize: 13, height: 1.35)),
      ],
    );
  }

  Widget _statusButton(ManualTest test, ManualTestStatus status, String label) {
    final bool selected = _results[test.id]?.status == status;
    final Color color = switch (status) {
      ManualTestStatus.passed => AppColors.credit(context),
      ManualTestStatus.failed => AppColors.debit(context),
      ManualTestStatus.skipped => AppColors.secondaryText(context),
    };
    return GestureDetector(
      onTap: () => _setStatus(test, status),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? color.withOpacity(0.18) : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected
                ? color
                : AppColors.secondaryText(context).withOpacity(0.35),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? color : AppColors.secondaryText(context),
            fontSize: 12,
            fontWeight: selected ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ),
    );
  }
}
