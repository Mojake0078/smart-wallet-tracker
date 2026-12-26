// النسخة الاحتياطية التلقائية: تصدير مجدول لملف على تليفونك، وتاريخ آخر نسخة
// ظاهر في الإعدادات — عشان المستخدم مايعتمدش على إنه يفتكر.
//
// الملف ده منطق الجدولة والملفات + صف الإعدادات. ما بيعرفش حاجة عن قاعدة
// البيانات: بياخد مخزن مفتاح/قيمة ووظيفة بتطلّع نص النسخة، فبيتختبر من غير
// تطبيق شغّال.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_icons.dart';
import 'auto_backup_scheduler.dart';
import 'backup_storage.dart';

/// هل النسخة التلقائية متاحة على الجهاز ده؟
///
/// من أندرويد ١٠ (API 29) الكتابة بتمر على MediaStore من غير أي صلاحية. على
/// ٩ وأقدم الكتابة على مجلد التنزيلات محتاجة صلاحية التخزين، والتطبيق
/// مابيطلبهاش، فالنسخة بتفشل — فبنقول للمستخدم إنها مش متاحة بدل ما نسيب
/// سويتش بيكدب عليه.
///
/// [osVersion] بيتاخد من `Platform.operatingSystemVersion` اللي بيجيب
/// «Android 14 (API 34)». لو الرقم مش مقروء (مش أندرويد، أو صيغة تانية)
/// بنسيب السلوك زي ما كان: متاحة.
bool automaticBackupAvailable({String? osVersion}) {
  final String version = osVersion ?? Platform.operatingSystemVersion;
  final RegExpMatch? match = RegExp(r'API (\d+)').firstMatch(version);
  if (match == null) return true;
  return int.parse(match.group(1)!) >= 29;
}

/// مخزن مفتاح/قيمة صغير (نفس شكل `LockKeyValueStore`، والخدمة بتعمله).
abstract class BackupMetaStore {
  Future<String?> readMeta(String key);
  Future<void> writeMeta(String key, String value);
}

/// إعدادات النسخة التلقائية وحالتها.
class AutoBackupSettings {
  const AutoBackupSettings({
    this.enabled = false,
    this.weekday = DateTime.saturday,
    this.hour = 3,
    this.since,
    this.lastAt,
    this.lastPath,
  });

  final bool enabled;

  /// ١ = الاثنين … ٧ = الأحد (نفس ترتيب `DateTime.weekday`).
  final int weekday;

  /// ساعة اليوم اللي النسخة بتتنفذ فيها (٠..٢٣).
  final int hour;

  /// وقت التفعيل: أول موعد بعد التفعيل هو أول نسخة، مش التفعيل نفسه.
  final DateTime? since;
  final DateTime? lastAt;
  final String? lastPath;

  AutoBackupSettings copyWith({
    bool? enabled,
    int? weekday,
    int? hour,
    DateTime? since,
    DateTime? lastAt,
    String? lastPath,
  }) => AutoBackupSettings(
    enabled: enabled ?? this.enabled,
    weekday: weekday ?? this.weekday,
    hour: hour ?? this.hour,
    since: since ?? this.since,
    lastAt: lastAt ?? this.lastAt,
    lastPath: lastPath ?? this.lastPath,
  );
}

class AutoBackupStore {
  AutoBackupStore(this.store);

  static const String enabledKey = 'auto_backup_enabled';
  static const String weekdayKey = 'auto_backup_weekday';
  static const String hourKey = 'auto_backup_hour';
  static const String sinceKey = 'auto_backup_since';
  static const String lastAtKey = 'auto_backup_last_at';
  static const String lastPathKey = 'auto_backup_last_path';

  final BackupMetaStore store;

  Future<AutoBackupSettings> read() async {
    final String? enabled = await store.readMeta(enabledKey);
    final String? weekday = await store.readMeta(weekdayKey);
    final String? hour = await store.readMeta(hourKey);
    final String? since = await store.readMeta(sinceKey);
    final String? lastAt = await store.readMeta(lastAtKey);
    final String? lastPath = await store.readMeta(lastPathKey);
    return AutoBackupSettings(
      enabled: enabled == '1',
      weekday: int.tryParse(weekday ?? '') ?? DateTime.saturday,
      hour: int.tryParse(hour ?? '') ?? 3,
      since: DateTime.tryParse(since ?? ''),
      lastAt: DateTime.tryParse(lastAt ?? ''),
      lastPath: lastPath,
    );
  }

  Future<void> write(AutoBackupSettings settings) async {
    await store.writeMeta(enabledKey, settings.enabled ? '1' : '0');
    await store.writeMeta(weekdayKey, '${settings.weekday}');
    await store.writeMeta(hourKey, '${settings.hour}');
    if (settings.since != null) {
      await store.writeMeta(
        sinceKey,
        settings.since!.toUtc().toIso8601String(),
      );
    }
    if (settings.lastAt != null) {
      await store.writeMeta(
        lastAtKey,
        settings.lastAt!.toUtc().toIso8601String(),
      );
    }
    if (settings.lastPath != null) {
      await store.writeMeta(lastPathKey, settings.lastPath!);
    }
  }

  Future<void> markRan({required DateTime at, required String path}) async {
    await store.writeMeta(lastAtKey, at.toUtc().toIso8601String());
    await store.writeMeta(lastPathKey, path);
  }
}

/// بينفّذ نسخة واحدة: بيطلّع نص النسخة، بيحفظها **بره** مساحة التطبيق،
/// وبيسجّل وقتها ومسارها.
///
/// الحفظ بره التطبيق مش تفصيلة: النسخة اللي جوه مساحة التطبيق بتتمسح مع إلغاء
/// التثبيت، وهو ده الوقت اللي محتاجها فيه.
class AutoBackupRunner {
  AutoBackupRunner({
    required this.store,
    required this.storage,
    required this.exportArchive,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final AutoBackupStore store;
  final BackupStorage storage;
  final Future<Uint8List> Function() exportArchive;
  final DateTime Function() _now;

  /// بيرجّع مسار الملف اللي المستخدم يقدر يلاقيه، أو null لو الحفظ فشل.
  Future<String?> run() async {
    final DateTime at = _now();
    final bytes = await exportArchive();
    final String name = autoBackupFileName(at);
    final String? path = await storage.save(fileName: name, bytes: bytes);
    if (path == null) return null;
    await store.markRan(at: at, path: path);
    return path;
  }
}

/// بيقرا الإعدادات المحفوظة ويطبّقها على المجدول. بيتنادى في كل فتح للتطبيق،
/// فالشغل المجدول بيرجع موجود بعد إعادة تشغيل التطبيق أو الجهاز (الشغل نفسه
/// محفوظ عند النظام، والقراءة دي بتعيد تسجيله لو النظام شاله).
Future<void> applyAutoBackupSchedule({
  required AutoBackupStore store,
  required AutoBackupScheduler scheduler,
}) async =>
    applyAutoBackupSettings(settings: await store.read(), scheduler: scheduler);

/// نفس الحاجة، بس بالإعدادات اللي في الإيد: اللي قاراها قبل كده في نفس
/// السلسلة مايقراهاش تاني.
Future<void> applyAutoBackupSettings({
  required AutoBackupSettings settings,
  required AutoBackupScheduler scheduler,
}) async {
  if (!settings.enabled) {
    await scheduler.cancel();
    return;
  }
  await scheduler.ensureWeekly(weekday: settings.weekday, hour: settings.hour);
}

/// آخر موعد (يوم + ساعة) حصل فعلاً، على أو قبل [now].
DateTime previousSlot(DateTime now, int weekday, int hour) {
  DateTime slot = DateTime(now.year, now.month, now.day, hour);
  while (slot.weekday != weekday) {
    slot = slot.subtract(const Duration(days: 1));
  }
  if (slot.isAfter(now)) slot = slot.subtract(const Duration(days: 7));
  return slot;
}

/// الموعد الجاي بعد [now].
DateTime nextSlot(DateTime now, int weekday, int hour) {
  DateTime slot = DateTime(now.year, now.month, now.day, hour);
  while (slot.weekday != weekday) {
    slot = slot.add(const Duration(days: 1));
  }
  if (!slot.isAfter(now)) slot = slot.add(const Duration(days: 7));
  return slot;
}

/// هل المفروض تتنفذ نسخة دلوقتي؟
///
/// القاعدة: عدّى موعد أسبوعي بعد آخر نسخة. أول تفعيل مش بينتج نسخة فوراً —
/// أول موعد بعده هو الأول، وده اللي بيمنع نسخة كل مرة التطبيق يتفتح.
bool isAutoBackupDue({
  required DateTime now,
  required AutoBackupSettings settings,
}) {
  if (!settings.enabled) return false;
  final DateTime? reference = settings.lastAt ?? settings.since;
  if (reference == null) return false;
  return previousSlot(now, settings.weekday, settings.hour).isAfter(reference);
}

/// اسم ملف النسخة: التاريخ بيقول إمتى اتعملت.
String autoBackupFileName(DateTime at) {
  String two(int v) => v.toString().padLeft(2, '0');
  return 'smart-wallet-auto-${at.year}-${two(at.month)}-${two(at.day)}.zip';
}

const List<String> _weekdayNames = <String>[
  'الاثنين',
  'الثلاثاء',
  'الأربعاء',
  'الخميس',
  'الجمعة',
  'السبت',
  'الأحد',
];

String weekdayLabel(int weekday) => _weekdayNames[(weekday - 1).clamp(0, 6)];

String hourLabel(int hour) {
  if (hour == 0) return '١٢ ص';
  if (hour < 12) return '$hour ص';
  if (hour == 12) return '١٢ م';
  return '${hour - 12} م';
}

/// «السبت ٥ ديسمبر، ٣ ص» — التاريخ اللي بيتعرض في الصف.
String backupWhenLabel(DateTime at) {
  final List<String> months = <String>[
    'يناير',
    'فبراير',
    'مارس',
    'أبريل',
    'مايو',
    'يونيو',
    'يوليو',
    'أغسطس',
    'سبتمبر',
    'أكتوبر',
    'نوفمبر',
    'ديسمبر',
  ];
  return '${weekdayLabel(at.weekday)} ${at.day} '
      '${months[at.month - 1]}، ${hourLabel(at.hour)}';
}

/// صف الإعدادات: سويتش، والموعد، وآخر نسخة، وزرار «نسخة الآن».
class AutoBackupTile extends StatefulWidget {
  const AutoBackupTile({
    super.key,
    required this.store,
    required this.onRunNow,
    this.scheduler,
    this.now,
    this.available,
  });

  final AutoBackupStore store;

  /// جدولة الشغل في الخلفية: بتتسجّل لما السويتش يتفتح، وتتلغي لما يتقفل،
  /// وبتتظبط من جديد لما الموعد يتغيّر.
  final AutoBackupScheduler? scheduler;

  /// بتنفّذ النسخة فعلاً وترجّع مسار الملف (أو null لو فشلت).
  final Future<String?> Function() onRunNow;
  final DateTime? now;

  /// هل النسخة التلقائية متاحة على الجهاز. null معناها اسأل النظام.
  final bool? available;

  @override
  State<AutoBackupTile> createState() => _AutoBackupTileState();
}

class _AutoBackupTileState extends State<AutoBackupTile> {
  AutoBackupSettings _settings = const AutoBackupSettings();
  bool _loading = true;
  bool _running = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final AutoBackupSettings settings = await widget.store.read();
    if (!mounted) return;
    setState(() {
      _settings = settings;
      _loading = false;
    });
  }

  DateTime get _now => widget.now ?? DateTime.now();

  Future<void> _toggle(bool enabled) async {
    final AutoBackupSettings next = _settings.copyWith(
      enabled: enabled,
      since: enabled ? (_settings.since ?? _now) : _settings.since,
    );
    await widget.store.write(next);
    if (enabled) {
      await widget.scheduler?.ensureWeekly(
        weekday: next.weekday,
        hour: next.hour,
      );
    } else {
      await widget.scheduler?.cancel();
    }
    if (!mounted) return;
    setState(() => _settings = next);
  }

  Future<void> _runNow() async {
    setState(() => _running = true);
    final String? path = await widget.onRunNow();
    await _load();
    if (!mounted) return;
    setState(() => _running = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        key: const Key('auto-backup-result'),
        content: Text(
          path == null
              ? 'النسخة ماعملتش. جرّب تاني.'
              : 'اتحفظت نسخة احتياطية في تليفونك.',
        ),
      ),
    );
  }

  Future<void> _pickTime() async {
    int weekday = _settings.weekday;
    int hour = _settings.hour;
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => Directionality(
        textDirection: TextDirection.rtl,
        child: StatefulBuilder(
          builder: (BuildContext context, StateSetter setDialogState) {
            return AlertDialog(
              title: const Text('موعد النسخة'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'اليوم',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.secondaryText(context),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: <Widget>[
                      for (var d = 1; d <= 7; d++)
                        ChoiceChip(
                          key: Key('auto-backup-day-$d'),
                          label: Text(weekdayLabel(d)),
                          selected: weekday == d,
                          onSelected: (_) => setDialogState(() => weekday = d),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'الساعة',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.secondaryText(context),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    children: <Widget>[
                      for (final int h in <int>[3, 9, 15, 21])
                        ChoiceChip(
                          key: Key('auto-backup-hour-$h'),
                          label: Text(hourLabel(h)),
                          selected: hour == h,
                          onSelected: (_) => setDialogState(() => hour = h),
                        ),
                    ],
                  ),
                ],
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('إلغاء'),
                ),
                TextButton(
                  key: const Key('auto-backup-save-time'),
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('حفظ'),
                ),
              ],
            );
          },
        ),
      ),
    );
    if (ok != true) return;
    final AutoBackupSettings next = _settings.copyWith(
      weekday: weekday,
      hour: hour,
    );
    await widget.store.write(next);
    if (next.enabled) {
      await widget.scheduler?.ensureWeekly(
        weekday: next.weekday,
        hour: next.hour,
      );
    }
    if (!mounted) return;
    setState(() => _settings = next);
  }

  @override
  Widget build(BuildContext context) {
    final Color secondary = AppColors.secondaryText(context);
    final String subtitle;
    if (_loading) {
      subtitle = 'بيتحمّل…';
    } else if (!_settings.enabled) {
      subtitle =
          'متوقفة — نسخة أسبوعية في «التنزيلات/SmartWallet» على '
          'تليفونك، بتفضل بعد إلغاء التثبيت';
    } else {
      final DateTime next = nextSlot(_now, _settings.weekday, _settings.hour);
      final String last = _settings.lastAt == null
          ? 'لسه ماعملتش نسخة'
          : 'آخر نسخة: ${backupWhenLabel(_settings.lastAt!.toLocal())}';
      subtitle =
          'كل ${weekdayLabel(_settings.weekday)} '
          '${hourLabel(_settings.hour)} — $last\n'
          'الجاية: ${backupWhenLabel(next)}';
    }
    // أقل من أندرويد ١٠: مفيش سويتش ولا موعد ولا «نسخة الآن» — الكتابة
    // نفسها هتفشل، فبنقول السبب بدل ما ندّي زرار بيكدب.
    if (!(widget.available ?? automaticBackupAvailable())) {
      return ListTile(
        key: const Key('settings-auto-backup-unavailable'),
        leading: const Icon(AppIcons.cloudArrowUp),
        title: const Text('نسخة احتياطية تلقائية'),
        subtitle: const Text('النسخة التلقائية متاحة من أندرويد ١٠ وأحدث.'),
      );
    }
    return Column(
      children: <Widget>[
        SwitchListTile(
          key: const Key('settings-auto-backup'),
          secondary: const Icon(AppIcons.cloudArrowUp),
          title: const Text('نسخة احتياطية تلقائية'),
          subtitle: Text(subtitle),
          isThreeLine: _settings.enabled && !_loading,
          value: _settings.enabled,
          onChanged: _loading ? null : _toggle,
        ),
        if (_settings.enabled)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Row(
              children: <Widget>[
                TextButton(
                  key: const Key('auto-backup-pick-time'),
                  onPressed: _pickTime,
                  child: const Text('غيّر الموعد'),
                ),
                const Spacer(),
                TextButton(
                  key: const Key('auto-backup-run-now'),
                  onPressed: _running ? null : _runNow,
                  child: Text(_running ? 'بتتعمل…' : 'نسخة الآن'),
                ),
              ],
            ),
          ),
        if (!_loading && _settings.enabled)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                'النسخة بتتحفظ في «التنزيلات/SmartWallet» — بتفضل بعد إلغاء '
                'تثبيت التطبيق. أندرويد بيأخّر الشغل المجدول لنافذة صيانة، '
                'فالفاصل ٧ أيام أو أكتر، مش ٧ بالظبط. الرفع لـDrive لسه مش '
                'مفعّل.',
                style: TextStyle(fontSize: 11, color: secondary),
              ),
            ),
          ),
      ],
    );
  }
}
