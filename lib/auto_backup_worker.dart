// الشغل الأسبوعي في الخلفية: بيتنفذ والتطبيق مقفول.
//
// النقطة اللي بتشتغل دي بتفتح قاعدة البيانات وتطلّع نفس نص النسخة اللي زرار
// «نسخة الآن» بيطلّعه، وتحفظه في «التنزيلات/SmartWallet» — نفس المكان، فمفيش
// نسختين من الملف في مكانين.
import 'package:flutter/widgets.dart';
import 'package:workmanager/workmanager.dart';

import 'auto_backup.dart';
import 'backup_storage.dart';
import 'main.dart' show DatabaseService;

@pragma('vm:entry-point')
void autoBackupCallbackDispatcher() {
  Workmanager().executeTask(
    (String task, Map<String, dynamic>? inputData) async {
      WidgetsFlutterBinding.ensureInitialized();
      try {
        final DatabaseService db = DatabaseService.instance;
        final AutoBackupSettings settings = await AutoBackupStore(db).read();
        // الشغل بيفضل مسجّل عند النظام؛ لو المستخدم قفل النسخة بعد كده،
        // النقطة دي مابتكتبش حاجة.
        if (!settings.enabled) return true;
        final String? path = await AutoBackupRunner(
          store: AutoBackupStore(db),
          storage: const DownloadsBackupStorage(),
          exportArchive: db.exportBackupArchive,
        ).run();
        return path != null;
      } catch (error) {
        debugPrint('AUTO_BACKUP_WORKER_FAILED >>> $error');
        return false;
      }
    },
  );
}
