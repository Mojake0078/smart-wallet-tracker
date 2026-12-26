// سجل الأعطال: بيكتب كل خطأ غير متوقع في ملف محلي دائم، بشكل آمن.
//
// قيد صارم: السجل ده هيسافر في إيميل، فممنوع يحتوي على أي حاجة شخصية —
// نص رسالة SMS، أرقام حسابات، مبالغ، أسماء. عشان كده بنمرّر كل حاجة عبر
// sanitizeForLog قبل ما تتكتب، ومش بنسجل أي نص رسالة من الأساس.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'app_info.dart' as info;
import 'app_name.dart';

/// إصدار التطبيق اللي بيتكتب في كل سطر: نفس اللي شاشة الإعدادات بتعرضه،
/// ومصدره الحزمة نفسها زي المانيفست.
String get kAppVersion => info.appVersion.packed;

/// أقصى حجم للسجل. لما يوصل له بنحتفظ بأحدث نص ونسيب الأقدم.
const int kMaxCrashLogBytes = 200 * 1024;

/// أرقام عربية (٠-٩) وفارسية (۰-۹) بتتحول لـASCII قبل التنضيف، وإلا المبالغ
/// المكتوبة بالأرقام العربية بتعدّي من كل القواعد.
String _normalizeDigits(String s) {
  const String arabic = '٠١٢٣٤٥٦٧٨٩';
  const String extended = '۰۱۲۳۴۵۶۷۸۹';
  final StringBuffer out = StringBuffer();
  for (final int rune in s.runes) {
    final String ch = String.fromCharCode(rune);
    final int a = arabic.indexOf(ch);
    if (a >= 0) {
      out.write(a);
      continue;
    }
    final int e = extended.indexOf(ch);
    if (e >= 0) {
      out.write(e);
      continue;
    }
    // الفاصلة العشرية والفاصلة الألفية بالعربي
    if (ch == '\u066B') {
      out.write('.');
      continue;
    }
    if (ch == '\u066C') {
      out.write(',');
      continue;
    }
    out.write(ch);
  }
  return out.toString();
}

/// العملات اللي بتظهر في رسائل البنوك المصرية.
const String _currency = r'(?:ج\.?م|جنيه|جنية|EGP|USD|EUR|SAR|AED|ريال|درهم)';

/// تنضيف نص قبل ما يتكتب في السجل.
///
/// القواعد (مختبرة في test/crash_log_test.dart):
/// - الأرقام العربية بتتحول لـASCII الأول.
/// - أي مبلغ جنب عملة بيتشال، في أي اتجاه («250 ج.م» و«EGP 250»).
/// - أي رقم فيه كسر عشري بيتشال (٢٥٠٫٠٠ و 250.00).
/// - أي 3 أرقام ورا بعض أو أكتر بتتحول لـ«[أرقام]» في نص الخطأ — ده بيغطي
///   آخر 4 أرقام كارت، والأرصدة، والمبالغ اللي من غير عملة («تم خصم 250»).
///   في التتبّع (stack) الحد 6 أرقام، عشان أرقام السطور (main.dart:1768)
///   تفضل مفيدة — التتبّع مافيهوش مبالغ ولا أرقام كروت.
/// - النص الطويل (اللي شكله رسالة) بيتقصّر لعدد حروف صغير.
String sanitizeForLog(
  String raw, {
  int maxChars = 600,
  int maxLines = 8,
  int numberDigits = 3,
}) {
  if (raw.isEmpty) return raw;
  String out = _normalizeDigits(raw);
  // مبالغ وعملات، الاتجاهين
  out = out.replaceAll(
    RegExp('[0-9][0-9,\\.]*\\s*$_currency', caseSensitive: false),
    '[مبلغ]',
  );
  out = out.replaceAll(
    RegExp('$_currency\\s*[0-9][0-9,\\.]*', caseSensitive: false),
    '[مبلغ]',
  );
  // أي رقم بكسر عشري
  out = out.replaceAll(RegExp(r'[0-9][0-9,]*\.[0-9]+'), '[أرقام]');
  // تجميعة أرقام: الحد الافتراضي 3، وفي التتبّع 6
  out = out.replaceAll(RegExp('[0-9]{$numberDigits,}'), '[أرقام]');
  // إيميلات و أرقام موبايل
  out = out.replaceAll(RegExp(r'[\w\.\-]+@[\w\.\-]+\.\w+'), '[بريد]');
  out = out.replaceAll(RegExp(r'\+?[0-9]{6,}'), '[رقم]');
  // تقصير الأسطر والنص
  final List<String> lines = out
      .split('\n')
      .map(
        (String l) => l.length > maxChars ? '${l.substring(0, maxChars)}…' : l,
      )
      .take(maxLines)
      .toList();
  out = lines.join('\n');
  if (out.length > maxChars * maxLines) {
    out = out.substring(0, maxChars * maxLines);
  }
  return out;
}

/// سطر واحد في السجل.
String formatCrashEntry({
  required DateTime when,
  required String screen,
  required String kind,
  required String detail,
  String? stack,
}) {
  final String stamp =
      '${when.year}-${when.month.toString().padLeft(2, '0')}-'
      '${when.day.toString().padLeft(2, '0')} '
      '${when.hour.toString().padLeft(2, '0')}:'
      '${when.minute.toString().padLeft(2, '0')}:'
      '${when.second.toString().padLeft(2, '0')}';
  final StringBuffer out = StringBuffer()
    ..writeln('--- $stamp | v$kAppVersion | $kind')
    ..writeln('الشاشة: ${screen.isEmpty ? 'غير معروفة' : screen}')
    ..writeln('الخطأ: ${sanitizeForLog(detail)}');
  if (stack != null && stack.trim().isNotEmpty) {
    out.writeln(
      'التتبّع: ${sanitizeForLog(stack, maxChars: 1200, maxLines: 12, numberDigits: 6)}',
    );
  }
  return out.toString();
}

/// كاتب السجل: ملف واحد محدود الحجم جنب قاعدة البيانات (مفيش صلاحيات جديدة).
class CrashLogger {
  CrashLogger({String? path, int maxBytes = kMaxCrashLogBytes})
    : _overridePath = path,
      _maxBytes = maxBytes;

  final String? _overridePath;
  final int _maxBytes;

  static CrashLogger? _instance;
  static CrashLogger get instance => _instance ??= CrashLogger();

  /// آخر شاشة اتعرّض لها المستخدم.
  String _lastScreen = '';
  String get lastScreen => _lastScreen;
  void setScreen(String name) => _lastScreen = name;

  bool _installed = false;

  Future<File> _file() async {
    final String path =
        _overridePath ?? p.join(await getDatabasesPath(), 'crash_log.txt');
    return File(path);
  }

  /// بيركّب المعالجات: أخطاء Flutter framework وأخطاء المنصة غير المعالجة.
  /// بيتنادى مرة واحدة من main.
  void install() {
    if (_installed) return;
    _installed = true;
    final FlutterExceptionHandler? previous = FlutterError.onError;
    FlutterError.onError = (FlutterErrorDetails details) {
      previous?.call(details);
      unawaited(
        record(
          kind: 'framework',
          detail: details.exceptionAsString(),
          stack: details.stack?.toString(),
        ),
      );
    };
    ui.PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
      unawaited(
        record(
          kind: 'platform',
          detail: error.toString(),
          stack: stack.toString(),
        ),
      );
      return true;
    };
  }

  Future<void> record({
    required String kind,
    required String detail,
    String? stack,
  }) async {
    try {
      final File file = await _file();
      final String entry = formatCrashEntry(
        when: DateTime.now(),
        screen: _lastScreen,
        kind: kind,
        detail: detail,
        stack: stack,
      );
      await file.writeAsString(entry, mode: FileMode.append, flush: true);
      await _trim(file);
    } catch (e) {
      debugPrint('CRASH_LOG_WRITE_FAILED >>> $e');
    }
  }

  /// بيقصّر الملف لو عدّى الحد: بيسيب أحدث نص ويشيل الأقدم.
  Future<void> _trim(File file) async {
    try {
      if (!await file.exists()) return;
      final int size = await file.length();
      if (size <= _maxBytes) return;
      final String content = await file.readAsString();
      final String tail = content.substring(content.length - (_maxBytes ~/ 2));
      final int firstBreak = tail.indexOf('--- ');
      final String kept = firstBreak >= 0 ? tail.substring(firstBreak) : tail;
      await file.writeAsString(
        '[تم تقصير السجل: الأقدم اتشال]\n$kept',
        flush: true,
      );
    } catch (e) {
      debugPrint('CRASH_LOG_TRIM_FAILED >>> $e');
    }
  }

  /// قراءة السجل الجاهز للإرسال. بيرجّع نص فاضي لو مفيش حاجة.
  Future<String> read() async {
    try {
      final File file = await _file();
      if (!await file.exists()) return '';
      return await file.readAsString();
    } catch (e) {
      debugPrint('CRASH_LOG_READ_FAILED >>> $e');
      return '';
    }
  }

  /// مسح السجل بعد ما المستخدم يبعته (اختياري، بيتم بأمره هو).
  Future<void> clear() async {
    try {
      final File file = await _file();
      if (await file.exists()) await file.delete();
    } catch (e) {
      debugPrint('CRASH_LOG_CLEAR_FAILED >>> $e');
    }
  }
}

/// طريقة توصيل السجل — قابلة للتبديل من غير ما الشاشة تتغير.
abstract class CrashLogTransport {
  const CrashLogTransport();

  String get label;

  /// بترجّع true لو السجل خرج فعلاً (اتحفظ/اتنسخ/اتفتح).
  Future<bool> deliver(BuildContext context, String log);
}

/// توقيع حفظ ملف — قابل للاستبدال في الاختبارات وفي أي طريقة توصيل تانية.
typedef CrashLogSaver = Future<String?> Function({
  required String fileName,
  required Uint8List bytes,
});

Future<String?> _saveViaSystemPicker({
  required String fileName,
  required Uint8List bytes,
}) {
  return FilePicker.platform.saveFile(
    dialogTitle: 'احفظ سجل الأعطال',
    fileName: fileName,
    type: FileType.any,
    bytes: bytes,
  );
}

/// الافتراضي: يحفظ السجل في ملف يختار المستخدم مكانه (منتقي النظام، بدون
/// صلاحيات). ده أبسط طريق يوصّل ملف مرفق بأي إيميل أو واتساب.
class FileSaveCrashLogTransport extends CrashLogTransport {
  const FileSaveCrashLogTransport({this.saver});

  final CrashLogSaver? saver;

  @override
  String get label => 'حفظ السجل في ملف';

  @override
  Future<bool> deliver(BuildContext context, String log) async {
    final DateTime now = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    final String name =
        'crash-log-${now.year}${two(now.month)}${two(now.day)}'
        '-${two(now.hour)}${two(now.minute)}.txt';
    final CrashLogSaver save = saver ?? _saveViaSystemPicker;
    final String? path = await save(
      fileName: name,
      bytes: Uint8List.fromList(utf8.encode(log)),
    );
    return path != null;
  }
}

/// الافتراضي بعد قرار صاحب المشروع: بيجهّز ملف السجل ويسلّمه لشيت المشاركة في النظام،
/// فيختار هو: Issue على GitHub، أو أي تطبيق تاني. مفيش إرسال تلقائي.
class ShareSheetCrashLogTransport extends CrashLogTransport {
  const ShareSheetCrashLogTransport({this.share});

  /// محقونة في الاختبارات عشان منفتحش شيت حقيقي.
  final Future<void> Function(List<XFile> files, String subject)? share;

  @override
  String get label => 'جهّز السجل للمشاركة';

  @override
  Future<bool> deliver(BuildContext context, String log) async {
    final DateTime now = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    final String name =
        'crash-log-${now.year}${two(now.month)}${two(now.day)}'
        '-${two(now.hour)}${two(now.minute)}.txt';
    final Directory dir = await Directory.systemTemp.createTemp('crash-log');
    final File file = File(p.join(dir.path, name));
    await file.writeAsString(log, flush: true);
    final Future<void> Function(List<XFile>, String) doShare =
        share ?? _shareViaSystem;
    await doShare(<XFile>[
      XFile(file.path, mimeType: 'text/plain'),
    ], 'سجل أعطال $kAppName');
    return true;
  }
}

Future<void> _shareViaSystem(List<XFile> files, String subject) {
  return Share.shareXFiles(files, subject: subject);
}

/// بديل: نسخ السجل للحافظة (لما مفيش ملف ينفع).
class ClipboardCrashLogTransport extends CrashLogTransport {
  const ClipboardCrashLogTransport();

  @override
  String get label => 'انسخ السجل';

  @override
  Future<bool> deliver(BuildContext context, String log) async {
    await Clipboard.setData(ClipboardData(text: log));
    return true;
  }
}
