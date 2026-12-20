// تذكير الدخل المتوقع: جدولة حقيقية عند النظام، في نطاق معرّفات لوحده.
//
// التطبيق عنده بالفعل notifier للاشتراكات (renewal_notifications.dart) بيرمي
// معرّفاته في نطاق 73000+، و`reconcile` بتاعه بيلغي كل تنبيه مش في خطة
// الاشتراكات — يعني أي تذكير دخل لو دخل في نفس النطاق كان هيتشال مع أول فتحة
// للتطبيق، أو الأسوأ: يلغي تنبيه اشتراك. عشان كده النطاق هنا 76000+، ومفيش
// دالة هنا بتلمس معرّف اشتراك ولا العكس.
//
// والصدق في الشاشة جزء من التصميم: التذكير ممكن ما يوصلش (إذن مرفوض، تطبيق
// مقفول، جدولة غير دقيقة بتتأخر شوية). الشاشة بتقول الكلام ده مع اليوم اللي
// التذكير هيتظبط عليه، مش بتوعد.
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'reminder_zone.dart';

import 'commitments.dart';
import 'money_format.dart';
import 'recurring_income.dart';
import 'renewal_notifications.dart';

/// أول معرّف في نطاق تذكير الدخل. النطاق 76000+ محجوز له هنا.
///
/// 73000+ لتنبيهات الاشتراكات، والنطاقين ما بيتقاطعوش أبدًا.
const int kIncomeReminderIdBase = 76000;

/// معرّف تذكير الدخل رقم [index] عند النظام.
int incomeReminderId(int index) => kIncomeReminderIdBase + index;

/// الساعة اللي التذكير بيتبعت فيها: ٩ الصبح بتوقيت الجهاز، زي تذكير الاشتراك.
const int kIncomeReminderHour = 9;

/// تذكير واحد مجدول.
class PlannedIncomeReminder {
  const PlannedIncomeReminder({
    required this.id,
    required this.at,
    required this.title,
    required this.body,
    required this.key,
  });

  final int id;
  final DateTime at;
  final String title;
  final String body;

  /// مفتاح الدخل اللي التذكير بتاعه، للعرض والتشخيص.
  final String key;
}

/// التذكيرات اللي المفروض تتجدول من قايمة الدخل المتكرر.
///
/// القاعدة: تذكير قبل اليوم المتوقع بيومين، الساعة ٩ الصبح. اليوم اللي فات أو
/// اللي هو النهاردة ما بيتجدولش — التطبيق ما بيعملش تذكير للماضي.
List<PlannedIncomeReminder> planIncomeReminders(
  List<RecurringIncome> incomes, {
  required DateTime now,
  int daysBefore = 2,
}) {
  final DateTime today = dayStart(now);
  final List<PlannedIncomeReminder> out = <PlannedIncomeReminder>[];
  for (int i = 0; i < incomes.length; i++) {
    final RecurringIncome income = incomes[i];
    final DateTime at = income.nextExpected.subtract(Duration(days: daysBefore));
    if (!at.isAfter(today)) continue;
    out.add(PlannedIncomeReminder(
      id: incomeReminderId(i),
      at: DateTime(at.year, at.month, at.day, kIncomeReminderHour),
      title: 'دخل متوقع بكرة',
      body: '${income.label}: ${formatMoney(income.amount)} متوقعين '
          '${income.nextExpected.day}/${income.nextExpected.month}. '
          'ده توقع من حركاتك، مش رصيد في حسابك.',
      key: income.key,
    ));
  }
  return out;
}

/// اللي الشاشة بتكلّمه. مفصول عن البلجن عشان الاختبار ما يلمسش قناة أندرويد.
abstract class IncomeReminderScheduler {
  /// بيطلب إذن الإشعارات في اللحظة اللي محتاجينه فيها.
  Future<ReminderToggleResult> ensurePermission();

  /// بيجدول التذكيرات، وبيلغي أي تذكير دخل قديم مش فيهم.
  Future<bool> scheduleAll(List<PlannedIncomeReminder> plan);

  /// بيلغي كل تذكيرات الدخل المجدولة.
  Future<void> cancelAll(Iterable<int> ids);
}

/// الجدولة الحقيقية عند النظام.
class LocalIncomeReminderScheduler implements IncomeReminderScheduler {
  LocalIncomeReminderScheduler({FlutterLocalNotificationsPlugin? plugin})
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _ready = false;

  static const AndroidNotificationDetails _details = AndroidNotificationDetails(
    kReminderChannelId,
    'تنبيهات الاشتراكات',
    channelDescription: 'تنبيه قبل ما يتجدد اشتراك أو ينزل دخل متوقع',
    importance: Importance.defaultImportance,
    priority: Priority.defaultPriority,
  );

  /// التهيئة مرة واحدة: المناطق الزمنية، ومنطقة الجهاز، والبلجن.
  ///
  /// نفس منطق notifier الاشتراكات: لو منطقة الجهاز مش معروفة، بنقع على فرق
  /// التوقيت الحالي بدل ما نسيب الجدولة على UTC — تذكير ٩ الصبح بتوقيت
  /// جرينتش في القاهرة بيوصل ١١، وده غلط واضح.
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
      debugPrint('INCOME_REMINDER_INIT_FAILED >>> $error');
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
      debugPrint('INCOME_REMINDER_PERMISSION_FAILED >>> $error');
      return ReminderToggleResult.failed;
    }
  }

  @override
  Future<bool> scheduleAll(List<PlannedIncomeReminder> plan) async {
    if (!await _ensureReady()) return false;
    try {
      for (final PlannedIncomeReminder reminder in plan) {
        await _plugin.zonedSchedule(
          id: reminder.id,
          title: reminder.title,
          body: reminder.body,
          scheduledDate: tz.TZDateTime.from(reminder.at, tz.local),
          notificationDetails: const NotificationDetails(android: _details),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          payload: 'income:${reminder.key}',
        );
      }
      return true;
    } catch (error) {
      debugPrint('INCOME_REMINDER_SCHEDULE_FAILED >>> $error');
      return false;
    }
  }

  @override
  Future<void> cancelAll(Iterable<int> ids) async {
    if (!await _ensureReady()) return;
    for (final int id in ids) {
      await _plugin.cancel(id: id);
    }
  }
}
