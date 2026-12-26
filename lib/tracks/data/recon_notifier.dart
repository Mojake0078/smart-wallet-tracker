/// تذكير الجرد: إشعار محلي في النظام، من غير سيرفر ومن غير إنترنت.
///
/// نفس الطريقة اللي تذكير الاشتراكات بيعملها (`renewal_notifications.dart`):
/// بلجن `flutter_local_notifications` الموجود أصلاً في التطبيق، وجدولة
/// «غير دقيقة» عشان ما تحتاجش صلاحية SCHEDULE_EXACT_ALARM. تذكير جرد أسبوعي
/// مش محتاج ثانية محددة.
///
/// الواجهة مفصولة عن البلجن عشان الاختبار ما يلمسش قناة أندرويد.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../reminder_zone.dart';

import 'recon.dart';

/// نتيجة محاولة تشغيل التذكير.
enum OraReconReminderResult { granted, denied, permanentlyDenied, failed }

/// اللي شاشة الجرد بتكلّمه.
abstract class OraReconNotifier {
  Future<OraReconReminderResult> ensurePermission();

  /// بيجدول تذكير في [at]، أو بيلغيه لو `null`.
  Future<void> schedule(DateTime? at);

  /// بيلغي أي تذكير مجدول.
  Future<void> cancel();
}

/// قناة الإشعارات. الاسم ثابت عشان ما يتعملش قناة جديدة عند المستخدم.
const String kOraReconChannelId = 'account_recon';
const int kOraReconNotificationId = 770041;

/// التنفيذ الحقيقي على الجهاز.
class LocalOraReconNotifier implements OraReconNotifier {
  LocalOraReconNotifier({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _ready = false;

  static const AndroidNotificationDetails _details = AndroidNotificationDetails(
    kOraReconChannelId,
    'تذكير جرد الحسابات',
    channelDescription: 'تذكير إنك تطابق رصيد البنك مع التطبيق',
    importance: Importance.defaultImportance,
    priority: Priority.defaultPriority,
  );

  Future<bool> _ensureReady() async {
    if (_ready) return true;
    try {
      tzdata.initializeTimeZones();
      // معرّف المنطقة من الجهاز هو الأولوية: هو اللي بيعرف التوقيت الصيفي.
      // الإزاحة فولباك بس (وبتقع على UTC لو مش ساعة كاملة) — التفاصيل في
      // reminder_zone.dart.
      String? identifier;
      try {
        identifier = (await FlutterTimezone.getLocalTimezone()).identifier;
      } catch (error) {
        debugPrint('REMINDER_ZONE_FALLBACK >>> $error');
      }
      final LocalZone zone = setLocalZone(
        identifier: identifier,
        offset: DateTime.now().timeZoneOffset,
      );
      if (!zone.exact) {
        debugPrint('REMINDER_ZONE_NOT_EXACT >>> التذكيرات على ${zone.name}');
      }
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        ),
      );
      _ready = true;
      return true;
    } catch (error) {
      debugPrint('ORA_RECON_INIT_FAILED >>> $error');
      return false;
    }
  }

  @override
  Future<OraReconReminderResult> ensurePermission() async {
    try {
      PermissionStatus status = await Permission.notification.status;
      if (!status.isGranted) {
        status = await Permission.notification.request();
      }
      if (status.isGranted || status.isLimited)
        return OraReconReminderResult.granted;
      if (status.isPermanentlyDenied)
        return OraReconReminderResult.permanentlyDenied;
      return OraReconReminderResult.denied;
    } catch (error) {
      debugPrint('ORA_RECON_PERMISSION_FAILED >>> $error');
      return OraReconReminderResult.failed;
    }
  }

  @override
  Future<void> schedule(DateTime? at) async {
    if (at == null) {
      await cancel();
      return;
    }
    if (!await _ensureReady()) return;
    try {
      await _plugin.zonedSchedule(
        id: kOraReconNotificationId,
        title: 'موعد جرد الحسابات',
        body: 'طابق رصيد البنك مع التطبيق وسجّل الفرق لو في فرق.',
        scheduledDate: tz.TZDateTime.from(at, tz.local),
        notificationDetails: const NotificationDetails(android: _details),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: 'ora-recon',
      );
    } catch (error) {
      // فشل الجدولة مابيوقفش الشاشة: الشاشة نفسها بتقول إن الجرد مستحق.
      debugPrint('ORA_RECON_SCHEDULE_FAILED >>> $error');
    }
  }

  @override
  Future<void> cancel() async {
    if (!await _ensureReady()) return;
    try {
      await _plugin.cancel(id: kOraReconNotificationId);
    } catch (error) {
      debugPrint('ORA_RECON_CANCEL_FAILED >>> $error');
    }
  }
}

/// التنفيذ اللي الشاشة بتستخدمه. الاختبار بيحط مكانه نسخة فاضية.
OraReconNotifier oraReconNotifier = LocalOraReconNotifier();

/// بيظبّط التذكير على الجرد الجاي بعد آخر صورة.
Future<void> syncOraReconReminder(
  OraReconJournal journal, {
  DateTime? now,
  OraReconNotifier? notifier,
}) async {
  final OraReconNotifier target = notifier ?? oraReconNotifier;
  final DateTime? next = journal.nextDue(now ?? DateTime.now());
  if (next == null) {
    await target.cancel();
    return;
  }
  // التذكير بيتبعت الصبح: 9 الصبح بتوقيت الجهاز.
  final DateTime at = DateTime(next.year, next.month, next.day, 9);
  await target.schedule(at.isBefore(now ?? DateTime.now()) ? null : at);
}
