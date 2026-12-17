// ملفات سطح الشاشة الرئيسية: المكان الوحيد اللي التطبيق والودجت بيتكلموا فيه.
//
// الودجت بيعيش في نفس العملية بس مش في نفس الشجرة، فمفيش طريقة تناديه بيها
// غير ملف على القرص. المجلد واحد على الجانبين:
//
//   `<app>/files/ora_surface/`
//     snapshot.json     الأرقام اللي التطبيق حسبها (التطبيق بيكتب، الودجت بيقرا)
//     settings.json     إعدادات السطح (التطبيق بيكتب، الودجت بيقرا)
//     quick_saves.jsonl إدخالات الودجت المستنية تتسجل (الودجت بيكتب، التطبيق بيقرا)
//
// مسار قواعد البيانات في أندرويد هو `<app>/databases`، فأبوه هو `<app>`،
// وتحته `files` — وده بالظبط `filesDir` اللي الجانب الأندرويدي بيقرا منه.
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart' show getDatabasesPath;

import 'surface_snapshot.dart';

/// مجلد التبادل في التطبيق الحقيقي.
Future<Directory> oraSurfaceDirectory() async {
  final String databases = await getDatabasesPath();
  return Directory(p.join(p.dirname(databases), 'files', 'ora_surface'));
}

/// إعدادات السطح. التأكيد قبل الحفظ **مفعّل افتراضيًا**، والمستخدم هو اللي
/// بيقفله من الإعدادات لو مش عايزه.
class SurfaceSettings {
  const SurfaceSettings({this.confirmBeforeSave = true});

  final bool confirmBeforeSave;

  SurfaceSettings copyWith({bool? confirmBeforeSave}) => SurfaceSettings(
        confirmBeforeSave: confirmBeforeSave ?? this.confirmBeforeSave,
      );

  Map<String, Object?> toJson() =>
      <String, Object?>{'confirm_before_save': confirmBeforeSave};

  String encode() => jsonEncode(toJson());

  /// أي ملف مش مفهوم بيرجع الإعداد الافتراضي — التأكيد مفعّل — بدل ما
  /// يسيب الحفظ السريع من غير سؤال.
  static SurfaceSettings fromJsonString(String raw) {
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is Map && decoded['confirm_before_save'] is bool) {
        return SurfaceSettings(
            confirmBeforeSave: decoded['confirm_before_save'] as bool);
      }
    } catch (_) {
      // ملف مقصوص أو مش JSON: الافتراضي هو التأكيد.
    }
    return const SurfaceSettings();
  }
}

/// إدخال جاي من الودجت ولسه ما اتسجلش في قاعدة البيانات.
class PendingQuickSave {
  const PendingQuickSave({
    required this.id,
    required this.type,
    required this.amount,
    required this.accountId,
    required this.note,
    required this.createdAt,
  });

  /// معرّف من الجانب الأندرويدي، وبيه بيتقفل التكرار لو التطبيق قفل في نص
  /// التسجيل وفتح تاني.
  final String id;

  /// `debit` أو `credit`.
  final String type;

  final double amount;

  /// الحساب اللي المستخدم اختاره، أو `null` لو سابها من غير حساب.
  final int? accountId;

  final String note;

  final DateTime createdAt;

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'type': type,
        'amount': amount,
        'account_id': accountId,
        'note': note,
        'created_at': createdAt.toIso8601String(),
      };

  /// سطر واحد من الملف. السطر اللي مش مفهوم بيرجع `null` وبعديه بيتشال،
  /// عشان سطر مكسور ما يقفش طابور كامل.
  static PendingQuickSave? fromJsonString(String line) {
    final String trimmed = line.trim();
    if (trimmed.isEmpty) return null;
    try {
      final Object? decoded = jsonDecode(trimmed);
      if (decoded is! Map) return null;
      final Object? id = decoded['id'];
      final Object? type = decoded['type'];
      final Object? amount = decoded['amount'];
      final Object? createdAt = decoded['created_at'];
      if (id is! String || id.isEmpty || type is! String || amount is! num) {
        return null;
      }
      final DateTime? parsed =
          createdAt is String ? DateTime.tryParse(createdAt) : null;
      if (parsed == null) return null;
      // الودجت بيكتب الوقت المحلي زي باقي التطبيق، وأي وقت جاي بمنطقة
      // زمنية بيتحوّل محلي عشان الشهر واليوم يتحسبوا بتوقيت المستخدم.
      final DateTime at = parsed.toLocal();
      final Object? accountId = decoded['account_id'];
      return PendingQuickSave(
        id: id,
        type: type,
        amount: amount.toDouble(),
        accountId: accountId is int ? accountId : null,
        note: '${decoded['note'] ?? ''}',
        createdAt: at,
      );
    } catch (_) {
      return null;
    }
  }
}

/// قراءة وكتابة ملفات السطح.
class SurfaceFiles {
  SurfaceFiles(this.directory);

  final Directory directory;

  static const String snapshotName = 'snapshot.json';
  static const String settingsName = 'settings.json';
  static const String pendingName = 'quick_saves.jsonl';

  File get snapshotFile => File(p.join(directory.path, snapshotName));
  File get settingsFile => File(p.join(directory.path, settingsName));
  File get pendingFile => File(p.join(directory.path, pendingName));

  Future<SurfaceSnapshot?> readSnapshot() async {
    final File file = snapshotFile;
    if (!await file.exists()) return null;
    try {
      return SurfaceSnapshot.fromJsonString(await file.readAsString());
    } catch (_) {
      return null;
    }
  }

  Future<void> writeSnapshot(SurfaceSnapshot snapshot) =>
      _writeAtomically(snapshotFile, snapshot.encode());

  Future<SurfaceSettings> readSettings() async {
    final File file = settingsFile;
    if (!await file.exists()) return const SurfaceSettings();
    try {
      return SurfaceSettings.fromJsonString(await file.readAsString());
    } catch (_) {
      return const SurfaceSettings();
    }
  }

  Future<void> writeSettings(SurfaceSettings settings) =>
      _writeAtomically(settingsFile, settings.encode());

  Future<List<PendingQuickSave>> readPending() async {
    final File file = pendingFile;
    if (!await file.exists()) return <PendingQuickSave>[];
    final String raw;
    try {
      raw = await file.readAsString();
    } catch (_) {
      return <PendingQuickSave>[];
    }
    final List<PendingQuickSave> entries = <PendingQuickSave>[];
    for (final String line in const LineSplitter().convert(raw)) {
      final PendingQuickSave? entry = PendingQuickSave.fromJsonString(line);
      if (entry != null) entries.add(entry);
    }
    return entries;
  }

  /// بيشيل الإدخالات اللي اتسجلت وبس. الملف بيتقرا تاني هنا، عشان إدخال
  /// الودجت كتبه في نفس اللحظة ما يضيعش مع الكتابة.
  Future<void> removePending(Set<String> handled) async {
    if (handled.isEmpty) return;
    final List<PendingQuickSave> current = await readPending();
    final List<PendingQuickSave> keep = current
        .where((PendingQuickSave entry) => !handled.contains(entry.id))
        .toList();
    if (keep.length == current.length) return;
    if (keep.isEmpty) {
      final File file = pendingFile;
      if (await file.exists()) await file.delete();
      return;
    }
    await _writeAtomically(
      pendingFile,
      keep.map((PendingQuickSave e) => jsonEncode(e.toJson())).join('\n'),
    );
  }

  /// الكتابة على ملف مؤقت وبعدين إعادة تسمية: الودجت ممكن يقرا الملف في أي
  /// لحظة، ومايقريش نص نصّه مكتوب.
  Future<void> _writeAtomically(File target, String content) async {
    await directory.create(recursive: true);
    final File temp = File('${target.path}.tmp');
    await temp.writeAsString(content, flush: true);
    await temp.rename(target.path);
  }
}
