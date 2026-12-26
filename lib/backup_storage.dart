// مكان ملف النسخة الاحتياطية: بره مساحة التطبيق، في مجلد يبان للمستخدم.
//
// السبب: النسخة اللي جوه مساحة التطبيق بتتمسح مع إلغاء التثبيت — وده بالظبط
// الوقت اللي المستخدم محتاجها فيه. المجلد «التنزيلات/SmartWallet» بيفضل موجود
// بعد إلغاء التثبيت، وأي مدير ملفات بيلاقيه.
//
// الكتابة نفسها في الكوتلن (`BackupStorage.kt`): من أندرويد ١٠ بيكتب من خلال
// MediaStore (من غير صلاحية)، وقبله في مجلد التنزيلات العام بصلاحية الكتابة.

import 'package:flutter/services.dart';

/// مجلد النسخ جوه «التنزيلات».
const String kBackupFolderName = 'SmartWallet';

/// اللي بيحفظ النسخة في مكان بره التطبيق.
abstract class BackupStorage {
  /// بيرجّع المسار اللي بيتعرض للمستخدم، أو null لو الكتابة فشلت.
  Future<String?> save({required String fileName, required Uint8List bytes});
}

/// النسخة الحقيقية: قناة للكوتلن.
class DownloadsBackupStorage implements BackupStorage {
  const DownloadsBackupStorage();

  static const MethodChannel channel = MethodChannel(
    'smart_wallet/backup_storage',
  );

  @override
  Future<String?> save({
    required String fileName,
    required Uint8List bytes,
  }) async {
    return channel.invokeMethod<String>('saveToDownloads', <String, Object?>{
      'fileName': fileName,
      'bytes': bytes,
    });
  }
}

/// المسار المتوقّع للعرض، لما المنصة ما ترجّعش مسار (أو في الاختبارات).
String backupDisplayPath(String fileName) =>
    'Download/$kBackupFolderName/$fileName';
