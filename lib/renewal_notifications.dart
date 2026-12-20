// تنبيه الاشتراك عند النظام: البلجن، والإذن، والجدولة.
//
// التطبيق كان بيقرا إشعارات البنك بس (notification_listener_service) ومابيبعتش
// ولا إشعار من نفسه. عشان كده الحاجة دي محتاجة بلجن + صلاحية:
//  • flutter_local_notifications (رخصة BSD-3، مجاني، بدون حساب ولا مفتاح):
//    جدولة تنبيه محلي في النظام من غير سيرفر ولا إنترنت — التطبيق أصلاً
//    مابيطلبش صلاحية إنترنت.
//  • timezone + flutter_timezone: الجدولة بتوقيت الجدار (٩ الصبح بتوقيت
//    الجهاز)، ومصر بتحوّل التوقيت صيفاً، فالثابت بالساعة غلط نص السنة.
//  • الصلاحية نفسها: POST_NOTIFICATIONS على أندرويد ١٣+، وبتتطلب أول ما
//    المستخدم يشغّل التذكير — مش عند فتح التطبيق.
//
// الجدولة «غير دقيقة» (inexactAllowWhileIdle) عن قصد: تذكير قبل الخصم بيومين
// مش محتاج ثانية محددة، والجدولة الدقيقة على أندرويد ١٢+ محتاجة صلاحية
// SCHEDULE_EXACT_ALARM اللي بتتوقف على موافقة جوجل في المتجر. النظام بيفضل
// يبعته في نفس الفترة، ومابيتأثرش بوضع توفير الطاقة.
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'reminder_zone.dart';

import 'renewal_reminders.dart';

/// نتيجة محاولة تشغيل التذكير، وهي كمان اللي الشاشة بتقول عليه للمستخدم.
enum ReminderToggleResult {
  /// الإذن موجود والتنبيه اتجدول.
  granted,

  /// الإذن موجود، بس مفيش وقت تذكير جاي (الخصم قريب أو تاريخه مش مسجّل).
  grantedNothingToSchedule,

  /// المستخدم قفل التذكير بنفسه.
  disabled,

  /// رفض الإذن دلوقتي. ممكن يتسأل تاني بعدين.
  denied,

  /// رفض نهائي: مفيش نافذة تطلب تاني، فالحل إعدادات النظام.
  permanentlyDenied,

  /// حصل خطأ (منطقة زمنية مش معروفة، أو النظام رفض الجدولة).
  failed,
}

/// اللي الصفحة بتكلّمه. مفصول عن البلجن عشان الاختبارات ماتلمسش قناة أندرويد.
abstract class RenewalNotifier {
  /// بيطلب إذن الإشعارات في اللحظة اللي محتاجينه فيها.
  Future<ReminderToggleResult> ensurePermission();

  /// بيجدول تذكير. نفس الاشتراك بيتستبدل تنبيهه، فمفيش تكرار.
  Future<void> schedule(PlannedReminder reminder);

  /// بيلغي تنبيه اشتراك (اتشال، اتوقف، أو المستخدم قفل التذكير).
  Future<void> cancel(int subscriptionId);

  /// بيطابق التنبيهات المجدولة مع الواقع: يلغي اللي مش في [plan] ويجدول
  /// اللي فيه. بيتنادى عند فتح التطبيق وبعد أي تغيير.
  Future<void> reconcile({
    required List<int> subscriptionIds,
    required List<PlannedReminder> plan,
  });
}

/// التنفيذ الحقيقي. الاختبارات بتحط مكانه نسخة مزيفة.
RenewalNotifier renewalNotifier = LocalRenewalNotifier();

/// قناة الإشعارات في النظام. الاسم ثابت: تغييره بيعمل قناة تانية عند
/// المستخدم بدل ما يعدّل اللي عنده.
const String kReminderChannelId = 'subscriptions';

class LocalRenewalNotifier implements RenewalNotifier {
  LocalRenewalNotifier({FlutterLocalNotificationsPlugin? plugin})
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _ready = false;

  static const AndroidNotificationDetails _details = AndroidNotificationDetails(
    kReminderChannelId,
    'تنبيهات الاشتراكات',
    channelDescription: 'تنبيه قبل ما يتجدد اشتراك',
    importance: Importance.defaultImportance,
    priority: Priority.defaultPriority,
  );

  /// التهيئة مرة واحدة: بيانات المناطق الزمنية، ومنطقة الجهاز، والبلجن.
  ///
  /// لو منطقة الجهاز مش معروفة بنقع على فرق التوقيت الحالي بتاع الجهاز نفسه
  /// (`Etc/GMT±n`) بدل ما نسيب الجدولة على UTC — تنبيه الساعة ٩ بتوقيت جرينتش
  /// في القاهرة بيوصل ١١ أو ١٢، وده غلط واضح للمستخدم.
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
      debugPrint('REMINDER_INIT_FAILED >>> $error');
      return false;
    }
  }

  @override
  Future<ReminderToggleResult> ensurePermission() async {
    try {
      PermissionStatus status = await Permission.notification.status;
      if (!status.isGranted) {
        status = await Permission.notification.request();
      }
      if (status.isGranted || status.isLimited) {
        return ReminderToggleResult.granted;
      }
      if (status.isPermanentlyDenied) {
        return ReminderToggleResult.permanentlyDenied;
      }
      return ReminderToggleResult.denied;
    } catch (error) {
      debugPrint('REMINDER_PERMISSION_FAILED >>> $error');
      return ReminderToggleResult.failed;
    }
  }

  Future<void> _schedule(PlannedReminder reminder) async {
    await _plugin.zonedSchedule(
      id: subscriptionReminderId(reminder.subscriptionId),
      title: reminder.title,
      body: reminder.body,
      scheduledDate: tz.TZDateTime.from(reminder.at, tz.local),
      notificationDetails: const NotificationDetails(android: _details),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      payload: 'subscription:${reminder.subscriptionId}',
    );
  }

  @override
  Future<void> schedule(PlannedReminder reminder) async {
    if (!await _ensureReady()) return;
    await _schedule(reminder);
  }

  @override
  Future<void> cancel(int subscriptionId) async {
    if (!await _ensureReady()) return;
    await _plugin.cancel(id: subscriptionReminderId(subscriptionId));
  }

  @override
  Future<void> reconcile({
    required List<int> subscriptionIds,
    required List<PlannedReminder> plan,
  }) async {
    try {
      if (!await _ensureReady()) return;
      final Set<int> keep = <int>{
        for (final PlannedReminder reminder in plan) reminder.subscriptionId,
      };
      for (final int id in subscriptionIds) {
        if (!keep.contains(id)) {
          await _plugin.cancel(id: subscriptionReminderId(id));
        }
      }
      for (final PlannedReminder reminder in plan) {
        await _schedule(reminder);
      }
    } catch (error) {
      // فشل الجدولة مابيوقفش التطبيق: الشاشة بتعرض حالة الاشتراك من الداتابيز،
      // والتنبيه حاجة إضافية.
      debugPrint('REMINDER_RECONCILE_FAILED >>> $error');
    }
  }
}

/// تشغيل التذكير لاشتراك واحد: الإذن الأول، وبعدين الجدولة.
Future<ReminderToggleResult> enableSubscriptionReminder({
  required int subscriptionId,
  required String label,
  required double amount,
  required DateTime? dueAt,
  required int daysBefore,
  DateTime? now,
  RenewalNotifier? notifier,
}) async {
  final RenewalNotifier target = notifier ?? renewalNotifier;
  final ReminderToggleResult permission = await target.ensurePermission();
  if (permission != ReminderToggleResult.granted) return permission;
  final DateTime? at = reminderTimeFor(
    dueAt: dueAt,
    daysBefore: daysBefore,
    now: now ?? DateTime.now(),
  );
  if (at == null || dueAt == null) return ReminderToggleResult.grantedNothingToSchedule;
  await target.schedule(PlannedReminder(
    subscriptionId: subscriptionId,
    at: at,
    title: kReminderTitle,
    body: reminderBodyFor(label: label, amount: amount, dueAt: dueAt),
  ));
  return ReminderToggleResult.granted;
}

/// مطابقة كل التنبيهات مع صفوف الاشتراكات المحفوظة.
Future<void> reconcileSubscriptionReminders(
  List<Map<String, dynamic>> subscriptions, {
  DateTime? now,
  RenewalNotifier? notifier,
}) async {
  final RenewalNotifier target = notifier ?? renewalNotifier;
  final List<PlannedReminder> plan =
      planReminders(subscriptions, now: now ?? DateTime.now());
  await target.reconcile(
    subscriptionIds: <int>[
      for (final Map<String, dynamic> row in subscriptions)
        if (row['id'] is num) (row['id'] as num).toInt(),
    ],
    plan: plan,
  );
}
