// ترتيب أقسام الرئيسية وستايلها — الحاجة اللي بيتحكم فيها من الإعدادات.
//
// القيم بتتحفظ في `app_meta` (نفس مكان إعدادات القفل والاسم)، والقراءة
// متسامحة: مفتاح غايب، أو JSON قديم، أو قسم اتشال من الكود — كله بيرجع
// لترتيب سليم بدل ما الرئيسية تفتح ناقصة أو تفصل.
import 'dart:convert';

import 'package:flutter/foundation.dart';

/// أقسام الرئيسية اللي بيتغيّر ترتيبها.
enum HomeSection { spendToday, accounts, quickActions, recent }

/// الترتيب الافتراضي: الأول سؤال «تقدر تصرف كام النهاردة»، وبعده الحسابات،
/// وبعدين الأفعال السريعة، وآخر حاجة الحركات.
const List<HomeSection> kDefaultHomeOrder = <HomeSection>[
  HomeSection.spendToday,
  HomeSection.accounts,
  HomeSection.quickActions,
  HomeSection.recent,
];

const Map<HomeSection, String> kHomeSectionTitles = <HomeSection, String>{
  HomeSection.spendToday: 'تقدر تصرف النهاردة',
  HomeSection.accounts: 'بطاقاتك وحساباتك',
  HomeSection.quickActions: 'الأفعال السريعة',
  HomeSection.recent: 'آخر العمليات',
};

/// الستايلات: لونين موجودين في التطبيق بالفعل، مش لغة بصرية جديدة.
const String kHomeStyleGreen = 'green';
const String kHomeStyleBlue = 'blue';

const Map<String, String> kHomeStyles = <String, String>{
  kHomeStyleGreen: 'الأخضر (الحالي)',
  kHomeStyleBlue: 'الأزرق',
};

/// مفتاح التخزين في `app_meta`.
const String kHomeLayoutMetaKey = 'home_layout_v1';

/// المكان اللي الترتيب بيتحفظ فيه. `DatabaseService` بيحققه بالفعل
/// (نفس `readMeta`/`writeMeta` اللي إعدادات القفل بتستخدمها).
abstract class HomeLayoutStore {
  Future<String?> readMeta(String key);

  Future<void> writeMeta(String key, String value);
}

@immutable
class HomeLayout {
  const HomeLayout({required this.order, required this.style});

  final List<HomeSection> order;
  final String style;

  static const HomeLayout defaults = HomeLayout(
    order: kDefaultHomeOrder,
    style: kHomeStyleGreen,
  );

  bool get isDefault =>
      style == kHomeStyleGreen && listEquals(order, kDefaultHomeOrder);

  HomeLayout copyWith({List<HomeSection>? order, String? style}) => HomeLayout(
        order: order ?? this.order,
        style: style ?? this.style,
      );

  String encode() => jsonEncode(<String, Object?>{
        'order': <String>[for (final HomeSection s in order) s.name],
        'style': style,
      });

  /// قراءة متسامحة. أي قسم مش معروف بيتشال، وأي قسم ناقص بيتحط في آخر
  /// القايمة بترتيبه الافتراضي — يعني الشاشة عمرها ما تطلع ناقصة قسم.
  static HomeLayout decode(String? raw) {
    if (raw == null || raw.trim().isEmpty) return defaults;
    Object? parsed;
    try {
      parsed = jsonDecode(raw);
    } catch (_) {
      return defaults;
    }
    if (parsed is! Map) return defaults;
    final List<HomeSection> order = <HomeSection>[];
    final Object? rawOrder = parsed['order'];
    if (rawOrder is List) {
      for (final Object? item in rawOrder) {
        final String name = '$item';
        for (final HomeSection section in HomeSection.values) {
          if (section.name == name && !order.contains(section)) {
            order.add(section);
          }
        }
      }
    }
    for (final HomeSection section in kDefaultHomeOrder) {
      if (!order.contains(section)) order.add(section);
    }
    final String style = '${parsed['style'] ?? kHomeStyleGreen}';
    return HomeLayout(
      order: order,
      style: kHomeStyles.containsKey(style) ? style : kHomeStyleGreen,
    );
  }

  static Future<HomeLayout> load(HomeLayoutStore store) async =>
      decode(await store.readMeta(kHomeLayoutMetaKey));

  Future<void> save(HomeLayoutStore store) =>
      store.writeMeta(kHomeLayoutMetaKey, encode());

  /// نقل قسم من مكان لمكان في قايمة الترتيب.
  static List<HomeSection> moveTo(
    List<HomeSection> order,
    int from,
    int to,
  ) {
    final List<HomeSection> next = List<HomeSection>.of(order);
    if (from < 0 || from >= next.length) return next;
    final int target = to.clamp(0, next.length - 1);
    final HomeSection moved = next.removeAt(from);
    next.insert(target, moved);
    return next;
  }
}
