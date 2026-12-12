// اختيار الثيم: مفتاح واحد في app_meta، بنفس طريقة إعدادات القفل.
//
// القاعدة اللي بتحكم الملف ده: الثيم مش بيانات. تغييره بيكتب مفتاح واحد
// (`app_theme_id`) ومش بيلمس الحسابات ولا المعاملات ولا `app_lock_*`، عشان
// اختيار شكل ما يصفّرش قفل ولا فلاتر ولا أرقام.
import 'package:flutter/foundation.dart';

import 'app_theme_tokens.dart';

/// نفس واجهة `LockKeyValueStore` — `DatabaseService` بتنفّذها أصلاً.
abstract class ThemeKeyValueStore {
  Future<String?> readMeta(String key);
  Future<void> writeMeta(String key, String value);
}

class ThemeStore {
  ThemeStore(this.store);

  /// المفتاح الوحيد اللي الملف ده بيكتبه.
  static const String themeIdKey = 'app_theme_id';

  final ThemeKeyValueStore store;

  Future<AppThemeId> read() async => themeIdFromName(await store.readMeta(themeIdKey));

  Future<void> write(AppThemeId id) => store.writeMeta(themeIdKey, id.name);
}

/// قيمة مش معروفة (نسخة أقدم، أو نص مكتوب بالإيد) بترجع «الأصلي» بدل ما
/// التطبيق يفتح على ثيم عشوائي.
AppThemeId themeIdFromName(String? name) {
  for (final AppThemeId id in AppThemeId.values) {
    if (id.name == name) return id;
  }
  return AppThemeId.original;
}

/// الحالة اللي شاشة الإعدادات بتقراها، والتطبيق بيبني عليها الثيم.
class ThemeController extends ChangeNotifier {
  ThemeController(this.store, {AppThemeId initial = AppThemeId.original})
      : _id = initial;

  final ThemeStore store;
  AppThemeId _id;

  AppThemeId get id => _id;

  /// بتتنادى مرة واحدة عند فتح التطبيق.
  Future<void> load() async {
    final AppThemeId stored = await store.read();
    if (stored != _id) {
      _id = stored;
      notifyListeners();
    }
  }

  /// الواجهة بتتغيّر الأول، والحفظ بعدها — نفس ترتيب القفل، عشان الضغطة
  /// تبان فوراً حتى لو الكتابة في القاعدة اتأخرت.
  Future<void> select(AppThemeId id) async {
    if (id == _id) return;
    _id = id;
    notifyListeners();
    await store.write(id);
  }
}
