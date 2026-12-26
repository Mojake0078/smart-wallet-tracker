// طابور الإدخالات اللي اتسجلت والشبكة مش موجودة.
//
// الوعد اللي المستخدم شافه: «اتحفظ وهيتزامن لما ترجع الشبكة»، وبعده «الإدخالات
// اللي ما اتزامنتش بتتشال بعد ٧ أيام». الملف ده هو الطابور نفسه: بيكتب الإدخال
// على القرص قبل أي حاجة تانية، فلو التطبيق اتقفل في نص الحفظ الإدخال ما يضيعش،
// وبيمسح اللي عدّى عليه ٧ أيام من غير مزامنة ويرجّع اللي اتشال عشان الشاشة
// تقول للمستخدم السبب.
//
// مفيش قاعدة بيانات ولا شبكة هنا: الملف بياخد مجلد ومنه بيقرا ويكتب، والساعة
// بتت injecting عشان الاختبار يقدّم الأيام من غير ما يستنى.
library;

import 'dart:convert';
import 'dart:io';

/// عمر الإدخال في الطابور قبل ما يتشال من غير مزامنة.
const Duration kQueuedEntryLifetime = Duration(days: 7);

/// إدخال واحد في الطابور.
class QueuedEntry {
  const QueuedEntry({
    required this.id,
    required this.capturedAt,
    required this.draft,
  });

  final String id;

  /// وقت ما المستخدم سجّل الإدخال.
  final DateTime capturedAt;

  /// الإدخال نفسه بحقوله. بيتحوّل لصف معاملة وقت المزامنة.
  final Map<String, Object?> draft;

  /// آخر وقت مسموح فيه بالإدخال ده في الطابور.
  DateTime get expiresAt => capturedAt.add(kQueuedEntryLifetime);

  Duration remaining(DateTime now) => expiresAt.difference(now);

  /// كام يوم باقي قبل ما يتشال. صفر معناها إنه اتشال خلاص.
  int remainingDays(DateTime now) {
    final Duration left = remaining(now);
    if (left.isNegative || left == Duration.zero) return 0;
    return (left.inHours / 24).ceil();
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'capturedAt': capturedAt.toIso8601String(),
    'draft': draft,
  };

  static QueuedEntry? fromJson(Map<String, Object?> json) {
    final Object? id = json['id'];
    final Object? captured = json['capturedAt'];
    final Object? draft = json['draft'];
    if (id is! String || captured is! String || draft is! Map) return null;
    final DateTime? capturedAt = DateTime.tryParse(captured);
    if (capturedAt == null) return null;
    return QueuedEntry(
      id: id,
      capturedAt: capturedAt,
      draft: draft.cast<String, Object?>(),
    );
  }
}

/// اللي اتشال من الطابور في مرة تنضيف، واللي فضل.
class QueuePurge {
  const QueuePurge({this.removed = const <QueuedEntry>[], this.kept = 0});

  final List<QueuedEntry> removed;
  final int kept;
}

/// الطابور نفسه، محفوظ في ملف JSON واحد.
class OfflineEntryQueue {
  OfflineEntryQueue({
    required Future<Directory> Function() directory,
    DateTime Function() now = DateTime.now,
  }) : _directory = directory,
       _now = now;

  final Future<Directory> Function() _directory;
  final DateTime Function() _now;

  static const String fileName = 'queue.json';

  int _sequence = 0;

  Future<File> _file() async {
    final Directory dir = await _directory();
    if (!dir.existsSync()) {
      dir.createSync(recursive: true);
    }
    return File('${dir.path}${Platform.pathSeparator}$fileName');
  }

  Future<List<QueuedEntry>> _read() async {
    final File file = await _file();
    if (!file.existsSync()) return <QueuedEntry>[];
    try {
      final Object? decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map) return <QueuedEntry>[];
      final Object? raw = decoded['entries'];
      if (raw is! List) return <QueuedEntry>[];
      final List<QueuedEntry> entries = <QueuedEntry>[];
      for (final Object? item in raw) {
        if (item is! Map) continue;
        final QueuedEntry? entry = QueuedEntry.fromJson(
          item.cast<String, Object?>(),
        );
        if (entry != null) entries.add(entry);
      }
      return entries;
    } on FormatException {
      // الملف اتخرب (كتابة اتقطعت). بنرجّع طابور فاضي بدل ما الشاشة تقع،
      // والملف بيتبني من أول وجديد عند أول إدخال.
      return <QueuedEntry>[];
    }
  }

  Future<void> _write(List<QueuedEntry> entries) async {
    final File file = await _file();
    await file.writeAsString(
      jsonEncode(<String, Object?>{
        'version': 1,
        'entries': <Map<String, Object?>>[
          for (final QueuedEntry entry in entries) entry.toJson(),
        ],
      }),
    );
  }

  /// بيضيف إدخال ويرجّعه بحالته المحفوظة.
  Future<QueuedEntry> add(Map<String, Object?> draft) async {
    final List<QueuedEntry> entries = await _read();
    final DateTime now = _now();
    final QueuedEntry entry = QueuedEntry(
      id: 'q-${now.microsecondsSinceEpoch}-${_sequence++}',
      capturedAt: now,
      draft: Map<String, Object?>.from(draft),
    );
    entries.add(entry);
    await _write(entries);
    return entry;
  }

  Future<List<QueuedEntry>> all() => _read();

  /// كل الإدخالات اللي في الطابور، مهما عدّى عليها وقت.
  ///
  /// قبل قرار المستخدم (١٩ ديسمبر ٢٠٢٦) كانت الدالة دي بتخفي أي إدخال عدّى
  /// عليه ٧ أيام، فكان الإدخال بيتشال من غير ما يتسجل. دلوقتي الإدخال بيفضل
  /// ظاهر لحد ما يتزامن فعلاً.
  Future<List<QueuedEntry>> pending() => _read();

  Future<void> remove(String id) async {
    final List<QueuedEntry> entries = await _read();
    entries.removeWhere((QueuedEntry entry) => entry.id == id);
    await _write(entries);
  }

  /// بينضّف اللي عدّى عليه [kQueuedEntryLifetime] من غير مزامنة.
  ///
  /// **مش مستخدمة في التطبيق بعد قرار المستخدم (١٩ ديسمبر ٢٠٢٦)**: الإدخال
  /// اللي المستخدم كتبه مايتشالش بالمدة. سايبينها للاختبارات القديمة بس.
  Future<QueuePurge> purgeExpired() async {
    final List<QueuedEntry> entries = await _read();
    final DateTime now = _now();
    final List<QueuedEntry> kept = <QueuedEntry>[];
    final List<QueuedEntry> removed = <QueuedEntry>[];
    for (final QueuedEntry entry in entries) {
      if (entry.expiresAt.isAfter(now)) {
        kept.add(entry);
      } else {
        removed.add(entry);
      }
    }
    if (removed.isNotEmpty) await _write(kept);
    return QueuePurge(removed: removed, kept: kept.length);
  }
}
