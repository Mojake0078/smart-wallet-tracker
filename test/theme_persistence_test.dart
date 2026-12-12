// اختيار الثيم: بيتحفظ، وبيرجع بعد إعادة الفتح، ومش بيلمس أي مفتاح تاني.
//
// الاختبار بيشتغل على مخزن وهمي في الذاكرة (زي اختبارات القفل)، فمش محتاج
// قاعدة بيانات ولا جهاز.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/theme/app_theme_tokens.dart';
import 'package:smart_bank_tracker_egypt/theme/theme_registry.dart';
import 'package:smart_bank_tracker_egypt/theme/theme_store.dart';

class _FakeStore implements ThemeKeyValueStore {
  _FakeStore([Map<String, String>? seed]) : values = <String, String>{...?seed};

  final Map<String, String> values;
  int writes = 0;

  @override
  Future<String?> readMeta(String key) async => values[key];

  @override
  Future<void> writeMeta(String key, String value) async {
    writes++;
    values[key] = value;
  }
}

void main() {
  test('defaults to «الأصلي» when nothing is stored', () async {
    final _FakeStore store = _FakeStore();
    final ThemeController controller = ThemeController(ThemeStore(store));
    await controller.load();
    expect(controller.id, AppThemeId.original);
    expect(store.writes, 0, reason: 'الفتح الأول ما بيكتبش حاجة');
  });

  test('a picked theme is written once and read back on restart', () async {
    final _FakeStore store = _FakeStore();
    final ThemeController first = ThemeController(ThemeStore(store));
    await first.load();
    await first.select(AppThemeId.safi);
    expect(first.id, AppThemeId.safi);
    expect(store.writes, 1);
    expect(store.values[ThemeStore.themeIdKey], 'safi');

    // إعادة فتح التطبيق: كنترولر جديد على نفس المخزن.
    final ThemeController second = ThemeController(ThemeStore(store));
    await second.load();
    expect(second.id, AppThemeId.safi);
  });

  test('picking the same theme twice writes nothing', () async {
    final _FakeStore store = _FakeStore(<String, String>{ThemeStore.themeIdKey: 'nabd'});
    final ThemeController controller = ThemeController(ThemeStore(store));
    await controller.load();
    await controller.select(AppThemeId.nabd);
    expect(store.writes, 0);
  });

  test('an unknown stored value falls back to «الأصلي»', () async {
    final _FakeStore store = _FakeStore(<String, String>{ThemeStore.themeIdKey: 'neon-2024'});
    final ThemeController controller = ThemeController(ThemeStore(store));
    await controller.load();
    expect(controller.id, AppThemeId.original);
  });

  test('switching a theme never touches the lock, filters or data keys', () async {
    // القفل والفلاتر مش في app_meta أصلًا، بس الاختبار بيتأكد إن الثيم مش
    // بيكتب غير مفتاحه: مفيش مفتاح تاني بيتغيّر مع تغيير الشكل.
    final _FakeStore store = _FakeStore(<String, String>{
      'app_lock_enabled': '1',
      'app_lock_timeout_minutes': '5',
      'last_inbox_import_at': '2026-12-12T20:00:00.000',
    });
    final Map<String, String> before = Map<String, String>.from(store.values);
    final ThemeController controller = ThemeController(ThemeStore(store));
    await controller.load();
    for (final AppThemeId id in AppThemeId.values) {
      await controller.select(id);
    }
    before.forEach((String key, String value) {
      expect(store.values[key], value, reason: '$key changed while switching themes');
    });
    expect(store.values.keys.toSet(), before.keys.toSet()..add(ThemeStore.themeIdKey));
  });

  test('every theme builds a ThemeData without throwing', () {
    // البناء ده اللي MaterialApp بيعمله؛ لو توكن ناقص بيرمي هنا.
    for (final AppThemeTokens t in kAppThemes.values.expand((m) => m.values)) {
      final ThemeData data = t.toThemeData();
      expect(data.scaffoldBackgroundColor, t.colours.bg);
      expect(data.cardColor, t.colours.surface);
      expect(data.brightness, t.brightness);
    }
  });
}
