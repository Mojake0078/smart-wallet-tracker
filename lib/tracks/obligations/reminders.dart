// تذكير سداد الكارت عند النظام.
//
// نفس نهج `renewal_notifications.dart`: القرار (إمتى، وهل ينفع) في
// `card_due.dart` من غير بلجن، والملف ده هو اللي بيكلّم النظام. الاختبارات
// بتحط مكانه نسخة مزيفة، فمفيش اختبار بيلمس قناة أندرويد.
//
// قاعدة البند: «تذكير مش قادر ينطلق لازم يقول كده بدل ما يقول إنه انطلق».
// عشان كده كل محاولة جدولة بترجّع `CardReminderStatus`، واللي مش scheduled
// بيبان للمستخدم بنصه وسببه.
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import '../../reminder_zone.dart';

import 'card_due.dart';

/// معرّف تنبيه الكارت عند النظام: واحد لكل كارت، فإعادة الجدولة بتستبدله.
int cardReminderId(int accountId) => 74000 + accountId;

/// قناة الإشعارات. الاسم ثابت، وتغييره بيعمل قناة تانية عند المستخدم.
const String kCardChannelId = 'card-due';

/// اللي الصفحة بتكلّمه.
abstract class ObligationReminderScheduler {
  /// بيطلب إذن الإشعارات في اللحظة اللي محتاجينه فيها.
  Future<bool> ensurePermission();

  /// بيجدول تنبيه. بيرجّع false لو النظام رفض.
  Future<bool> schedule({
    required int id,
    required DateTime at,
    required String title,
    required String body,
  });

  Future<void> cancel(int id);
}

/// التنفيذ الحقيقي. الاختبارات بتحط مكانه نسخة مزيفة.
ObligationReminderScheduler obligationReminderScheduler =
    LocalObligationReminderScheduler();

class LocalObligationReminderScheduler implements ObligationReminderScheduler {
  LocalObligationReminderScheduler({FlutterLocalNotificationsPlugin? plugin})
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _ready = false;

  static const AndroidNotificationDetails _details = AndroidNotificationDetails(
    kCardChannelId,
    'مواعيد سداد الكروت',
    channelDescription: 'تنبيه قبل موعد سداد كارت الائتمان',
    importance: Importance.defaultImportance,
    priority: Priority.defaultPriority,
  );

  /// التهيئة مرة واحدة: المناطق الزمنية، ومنطقة الجهاز، والبلجن.
  ///
  /// لو منطقة الجهاز مش معروفة بنقع على فرق التوقيت الحالي، عشان تنبيه
  /// «٩ الصبح» ما يتحوّلش لـ11 بتوقيت القاهرة.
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
      debugPrint('CARD_REMINDER_INIT_FAILED >>> $error');
      return false;
    }
  }

  @override
  Future<bool> ensurePermission() async {
    try {
      PermissionStatus status = await Permission.notification.status;
      if (!status.isGranted) {
        status = await Permission.notification.request();
      }
      return status.isGranted || status.isLimited;
    } catch (error) {
      debugPrint('CARD_REMINDER_PERMISSION_FAILED >>> $error');
      return false;
    }
  }

  @override
  Future<bool> schedule({
    required int id,
    required DateTime at,
    required String title,
    required String body,
  }) async {
    if (!await _ensureReady()) return false;
    try {
      await _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: tz.TZDateTime.from(at, tz.local),
        notificationDetails: const NotificationDetails(android: _details),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: 'card:$id',
      );
      return true;
    } catch (error) {
      debugPrint('CARD_REMINDER_SCHEDULE_FAILED >>> $error');
      return false;
    }
  }

  @override
  Future<void> cancel(int id) async {
    if (!await _ensureReady()) return;
    try {
      await _plugin.cancel(id: id);
    } catch (error) {
      debugPrint('CARD_REMINDER_CANCEL_FAILED >>> $error');
    }
  }
}

/// تشغيل تذكير كارت واحد: القرار، وبعدين الإذن، وبعدين الجدولة.
///
/// بترجّع الحالة اللي الشاشة بتعرضها. الحالة اللي مش scheduled معناها التنبيه
/// مش هيتنبه، والشاشة بتقول كده.
Future<CardReminderStatus> applyCardReminder({
  required CardTerms terms,
  required DateTime now,
  ObligationReminderScheduler? scheduler,
}) async {
  final ObligationReminderScheduler target =
      scheduler ?? obligationReminderScheduler;
  final CardReminderStatus planned = cardReminderStatus(terms: terms, now: now);
  if (planned.state != CardReminderState.scheduled) {
    await target.cancel(cardReminderId(terms.accountId));
    return planned;
  }
  final bool permission = await target.ensurePermission();
  if (!permission) {
    return cardReminderAfterAttempt(
      planned: planned,
      permissionGranted: false,
      scheduled: false,
    );
  }
  final DateTime? at = planned.at;
  final DateTime? due = nextDueDate(terms.dueDay, now);
  final bool scheduled = at != null &&
      due != null &&
      await target.schedule(
        id: cardReminderId(terms.accountId),
        at: at,
        title: kCardReminderTitle,
        body: cardReminderBody(
          cardName: terms.cardName,
          minimumDue: terms.minimumDue,
          due: due,
        ),
      );
  return cardReminderAfterAttempt(
    planned: planned,
    permissionGranted: true,
    scheduled: scheduled,
  );
}
