// إشعارات الميزانية عند النظام.
//
// نفس البلجن اللي الاشتراكات بتستعمله (flutter_local_notifications)، وقناة
// تانية باسمها عشان المستخدم يقدر يقفل تنبيهات الميزانية لوحده من إعدادات
// النظام من غير ما يقفل تنبيهات الاشتراكات.
//
// الإشعار بيتبعت في لحظته (show) مش مجدول: الميزانية بتتعدّى لما رسالة بنك
// توصل، والتطبيق بيحسب النسبة وقتها. مفيش سيرفر ولا إنترنت، زي باقي التطبيق.
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';

/// اللي الشاشة والتحديث بيكلّموه. الاختبارات بتحط نسخة مزيفة، فمفيش قناة
/// أندرويد بتتلمس في الاختبار.
abstract class BudgetNotifier {
  /// بيطلب إذن الإشعارات في اللحظة اللي محتاجينه فيها.
  Future<bool> ensurePermission();

  /// بيبعت إشعار دلوقتي. [id] ثابت لكل تنبيه عشان ما يتكررش في شريط النظام.
  Future<void> show({
    required int id,
    required String title,
    required String body,
  });
}

/// التنفيذ الحقيقي.
class LocalBudgetNotifier implements BudgetNotifier {
  LocalBudgetNotifier({FlutterLocalNotificationsPlugin? plugin})
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _ready = false;

  /// قناة الإشعارات. الاسم ثابت: تغييره بيعمل قناة تانية عند المستخدم.
  static const String channelId = 'budgets';

  static const AndroidNotificationDetails _details = AndroidNotificationDetails(
    channelId,
    'تنبيهات الميزانية',
    channelDescription: 'تنبيه قبل ما تعدّي حد الميزانية',
    importance: Importance.defaultImportance,
    priority: Priority.defaultPriority,
  );

  Future<bool> _ensureReady() async {
    if (_ready) return true;
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        ),
      );
      _ready = true;
      return true;
    } catch (error) {
      debugPrint('BUDGET_NOTIF_INIT_FAILED >>> $error');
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
      debugPrint('BUDGET_NOTIF_PERMISSION_FAILED >>> $error');
      return false;
    }
  }

  @override
  Future<void> show({
    required int id,
    required String title,
    required String body,
  }) async {
    try {
      if (!await _ensureReady()) return;
      await _plugin.show(
        id: id,
        title: title,
        body: body,
        notificationDetails: const NotificationDetails(android: _details),
        payload: 'budget:$id',
      );
    } catch (error) {
      // فشل الإشعار مابيوقفش الشاشة: الأرقام في الداتابيز، والتنبيه حاجة إضافية.
      debugPrint('BUDGET_NOTIF_SHOW_FAILED >>> $error');
    }
  }
}

/// التنبيه الحقيقي. الاختبارات بتستبدله.
BudgetNotifier budgetNotifier = LocalBudgetNotifier();

/// معرّف إشعار ثابت من مفتاح التنبيه.
///
/// مفتاح التنبيه نص (`أكل|near|2026-12`)، وأندرويد عايز رقم. بناخد بصمة
/// بسيطة ثابتة (مش hashCode بتاع Dart، اللي بيتغيّر بين التشغيلات) عشان نفس
/// التنبيه يستبدل نفسه بدل ما يكرر.
int budgetNotificationId(String alertKey) {
  int hash = 0;
  for (final int unit in alertKey.codeUnits) {
    hash = (hash * 31 + unit) & 0x7fffffff;
  }
  return hash % 100000;
}
