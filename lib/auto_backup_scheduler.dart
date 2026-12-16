// جدولة النسخة الاحتياطية في الخلفية: شغل أسبوعي عند النظام (WorkManager).
//
// الحد اللي لازم يتقال صريح: أندرويد مابيوعدش بوقت بالثانية. الشغل الدوري
// بيتنفذ في نافذة صيانة، والنظام بيجمّعه مع شغل تطبيقات تانية وبيأخّره لو
// الجهاز في وضع توفير طاقة. اللي مضمون: الشغل مسجّل عند النظام وبيقوم حتى لو
// التطبيق مقفول، والفاصل بين النسخ **٧ أيام أو أكتر**، مش ٧ أيام بالظبط.
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:workmanager/workmanager.dart';

import 'auto_backup.dart';

abstract class AutoBackupScheduler {
  Future<void> ensureWeekly({required int weekday, required int hour});
  Future<void> cancel();
}

/// المجدول الحقيقي على أندرويد.
///
/// workmanager من 0.10 بقى federated وفيه تنفيذ لينكس بيشغّل عمليات حقيقية؛
/// التطبيق أندرويد بس، فمن بره الموبايل (زي الاختبارات على المكنة) بنسيب
/// الجدولة على طول بدل ما نفتح عمليات مالهاش لازمة.
bool get _workManagerSupported => Platform.isAndroid || Platform.isIOS;

class WorkManagerAutoBackupScheduler implements AutoBackupScheduler {
  const WorkManagerAutoBackupScheduler();

  static const String uniqueName = 'smart-wallet-auto-backup';
  static const String taskName = 'autoBackupTask';

  @override
  Future<void> ensureWeekly({required int weekday, required int hour}) async {
    if (!_workManagerSupported) return;
    // إعادة التسجيل بنفس الاسم بتستبدل القديم، فالتسجيل بيتكرر بأمان في كل
    // فتح للتطبيق من غير ما يبقى فيه شغلين.
    //
    // أي فشل من الناحية دي مابيوصلش للمستخدم كعطل في التطبيق: النسخة اليدوية
    // والنسخة عند الفتح شغالين، والشغل المجدول هو الزيادة. بنسجّل الفشل وبنكمّل.
    try {
      await Workmanager().registerPeriodicTask(
        uniqueName,
        taskName,
        frequency: const Duration(days: 7),
        initialDelay: delayUntilNextSlot(DateTime.now(), weekday, hour),
        existingWorkPolicy: ExistingPeriodicWorkPolicy.replace,
      );
    } catch (error) {
      debugPrint('AUTO_BACKUP_SCHEDULE_FAILED >>> $error');
    }
  }

  @override
  Future<void> cancel() async {
    if (!_workManagerSupported) return;
    try {
      await Workmanager().cancelByUniqueName(uniqueName);
    } catch (error) {
      debugPrint('AUTO_BACKUP_CANCEL_FAILED >>> $error');
    }
  }
}

/// الوقت الباقي لحد أول موعد.
Duration delayUntilNextSlot(DateTime now, int weekday, int hour) =>
    nextSlot(now, weekday, hour).difference(now);
