// التصنيفات في مكان واحد: الاسم بالعربي والإنجليزي، والأيقونة، واللون.
//
// القائمة دي اتحاد قوائم تلات تطبيقات مرجعية (HomeSum وORA وSAY) بعد حذف
// المكرر: 45 تصنيف مصروف و5 تصنيفات دخل، زائد «دخل» العام اللي المحلّل بيرجّعه
// لما الرسالة تبقى إيداع من غير سبب واضح — 51 سطر. الأسماء العربية صياغتنا،
// مش نصوص التطبيقات نفسها.
//
// أكل ومطاعم منفصلين زي ما صاحب المشروع طلب: أكل = بقالة وسوبر ماركت، ومطاعم = أكل
// بره. الاتنين ظاهرين في المنتقي على نفس المستوى، و`parent` بيسجّل إن المرجع
// بيحطهم تحت «أكل» عشان نقدر نعرضهم مجمّعين بعدين من غير ما نغيّر المنتقي.
//
// `matches` هنا مش خريطة كلمات مفتاحية: دي بس بتوصّل النص العربي القديم
// المحفوظ في عمود category بالتصنيف الجديد. توسيع مطابقة المرسل والمتجر مسؤولية
// مسار المالية، مش الملف ده.
//
// التصنيفات اللي المستخدم بيضيفها بنفسه مش هنا: بتتخزن في جدول
// custom_categories وبتتحمّل في `kCustomCategories` وقت التشغيل.
import 'package:flutter/material.dart';

import 'app_icons.dart';

enum CategoryKind { expense, income }

@immutable
class AppCategory {
  const AppCategory({
    required this.id,
    required this.nameAr,
    required this.nameEn,
    required this.icon,
    required this.color,
    this.matches = const <String>[],
    this.parent,
    this.kind = CategoryKind.expense,
  });

  /// معرّف ثابت، بيتخزن في قاعدة البيانات.
  final String id;
  final String nameAr;
  final String nameEn;
  final IconData icon;
  final Color color;

  /// كلمات بتطابق نص التصنيف المحفوظ قبل الترحيل.
  final List<String> matches;

  /// معرّف التصنيف الأب في المرجع (مش مستخدم في المنتقي، اللي بيفضل مسطّح).
  final String? parent;

  final CategoryKind kind;

  /// الاسم اللي بيتعرض في الواجهة العربية.
  String get label => nameAr;
}

/// التصنيفات المضافة من المستخدم، بتتحمّل من قاعدة البيانات عند التشغيل.
/// القائمة دي هي الحل الوحيد اللي بيخلي `categoryFor` يعرف التصنيف المخصص.
final List<AppCategory> kCustomCategories = <AppCategory>[];

void setCustomCategories(List<AppCategory> categories) {
  kCustomCategories
    ..clear()
    ..addAll(categories);
}

/// التصنيفات كلها: 45 مصروف + 6 دخل (خمسة مسمّاة وواحد عام).
const List<AppCategory> kCategories = <AppCategory>[
  AppCategory(
    id: 'food',
    nameAr: 'أكل',
    nameEn: 'Food',
    icon: AppIcons.basket,
    color: Color(0xFF10B981),
    kind: CategoryKind.expense,
    matches: <String>['طعام', 'مطعم', 'بقالة', 'سوبر ماركت'],
  ),
  AppCategory(
    id: 'restaurants',
    nameAr: 'مطاعم',
    nameEn: 'Restaurants',
    icon: AppIcons.forkKnife,
    color: Color(0xFFF97316),
    kind: CategoryKind.expense,
    parent: 'food',
  ),
  AppCategory(
    id: 'coffee',
    nameAr: 'قهوة',
    nameEn: 'Coffee',
    icon: AppIcons.coffee,
    color: Color(0xFFA16207),
    kind: CategoryKind.expense,
    parent: 'food',
  ),
  AppCategory(
    id: 'transport',
    nameAr: 'مواصلات',
    nameEn: 'Transport',
    icon: AppIcons.car,
    color: Color(0xFF3B82F6),
    kind: CategoryKind.expense,
    matches: <String>['مواصلات', 'وقود', 'بنزين', 'تاكسي'],
  ),
  AppCategory(
    id: 'fuel',
    nameAr: 'وقود',
    nameEn: 'Fuel',
    icon: AppIcons.gasPump,
    color: Color(0xFF0EA5E9),
    kind: CategoryKind.expense,
    parent: 'car',
  ),
  AppCategory(
    id: 'car',
    nameAr: 'سيارة',
    nameEn: 'Vehicle',
    icon: AppIcons.carProfile,
    color: Color(0xFF1D4ED8),
    kind: CategoryKind.expense,
  ),
  AppCategory(
    id: 'maintenance',
    nameAr: 'صيانة وإصلاحات',
    nameEn: 'Maintenance',
    icon: AppIcons.wrench,
    color: Color(0xFF64748B),
    kind: CategoryKind.expense,
    parent: 'car',
  ),
  AppCategory(
    id: 'shopping',
    nameAr: 'تسوق',
    nameEn: 'Shopping',
    icon: AppIcons.shoppingBag,
    color: Color(0xFF8B5CF6),
    kind: CategoryKind.expense,
    matches: <String>['تسوق', 'شراء'],
  ),
  AppCategory(
    id: 'clothing',
    nameAr: 'ملابس',
    nameEn: 'Clothing',
    icon: AppIcons.tShirt,
    color: Color(0xFFD946EF),
    kind: CategoryKind.expense,
    parent: 'shopping',
  ),
  AppCategory(
    id: 'furniture',
    nameAr: 'أثاث',
    nameEn: 'Furniture',
    icon: AppIcons.armchair,
    color: Color(0xFF92400E),
    kind: CategoryKind.expense,
    parent: 'shopping',
  ),
  AppCategory(
    id: 'electronics',
    nameAr: 'إلكترونيات',
    nameEn: 'Electronics',
    icon: AppIcons.devices,
    color: Color(0xFF4F46E5),
    kind: CategoryKind.expense,
    parent: 'shopping',
  ),
  AppCategory(
    id: 'bills',
    nameAr: 'فواتير',
    nameEn: 'Bills',
    icon: AppIcons.receipt,
    color: Color(0xFFF59E0B),
    kind: CategoryKind.expense,
    matches: <String>['فاتورة', 'فواتير'],
  ),
  AppCategory(
    id: 'utilities',
    nameAr: 'مرافق',
    nameEn: 'Utilities',
    icon: AppIcons.lightning,
    color: Color(0xFFEAB308),
    kind: CategoryKind.expense,
    parent: 'bills',
    matches: <String>['كهرباء', 'مياه', 'غاز'],
  ),
  AppCategory(
    id: 'rent',
    nameAr: 'إيجار',
    nameEn: 'Rent',
    icon: AppIcons.buildings,
    color: Color(0xFFB45309),
    kind: CategoryKind.expense,
    parent: 'bills',
    matches: <String>['إيجار'],
  ),
  AppCategory(
    id: 'internet_mobile',
    nameAr: 'إنترنت وموبايل',
    nameEn: 'Internet & Phone',
    icon: AppIcons.wifiHigh,
    color: Color(0xFF06B6D4),
    kind: CategoryKind.expense,
    parent: 'bills',
    matches: <String>['إنترنت', 'موبايل'],
  ),
  AppCategory(
    id: 'subscriptions',
    nameAr: 'اشتراكات',
    nameEn: 'Subscriptions',
    icon: AppIcons.arrowsClockwise,
    color: Color(0xFF7C3AED),
    kind: CategoryKind.expense,
  ),
  AppCategory(
    id: 'installments',
    nameAr: 'أقساط',
    nameEn: 'Installments',
    icon: AppIcons.calendarDots,
    color: Color(0xFF0891B2),
    kind: CategoryKind.expense,
  ),
  AppCategory(
    id: 'home',
    nameAr: 'منزل',
    nameEn: 'Home',
    icon: AppIcons.house,
    color: Color(0xFF059669),
    kind: CategoryKind.expense,
  ),
  AppCategory(
    id: 'health',
    nameAr: 'صحة',
    nameEn: 'Health',
    icon: AppIcons.firstAid,
    color: Color(0xFFEF4444),
    kind: CategoryKind.expense,
    matches: <String>['صحة', 'دكتور', 'مستشفى'],
  ),
  AppCategory(
    id: 'pharmacy',
    nameAr: 'صيدلية',
    nameEn: 'Pharmacy',
    icon: AppIcons.pill,
    color: Color(0xFFDC2626),
    kind: CategoryKind.expense,
    parent: 'health',
  ),
  AppCategory(
    id: 'sports',
    nameAr: 'رياضة وجيم',
    nameEn: 'Fitness',
    icon: AppIcons.barbell,
    color: Color(0xFF16A34A),
    kind: CategoryKind.expense,
    parent: 'health',
  ),
  AppCategory(
    id: 'education',
    nameAr: 'تعليم',
    nameEn: 'Education',
    icon: AppIcons.graduationCap,
    color: Color(0xFF6366F1),
    kind: CategoryKind.expense,
    matches: <String>['تعليم', 'مدرسة', 'جامعة'],
  ),
  AppCategory(
    id: 'kids',
    nameAr: 'أطفال',
    nameEn: 'Kids',
    icon: AppIcons.baby,
    color: Color(0xFFF472B6),
    kind: CategoryKind.expense,
  ),
  AppCategory(
    id: 'entertainment',
    nameAr: 'ترفيه',
    nameEn: 'Entertainment',
    icon: AppIcons.filmStrip,
    color: Color(0xFFEC4899),
    kind: CategoryKind.expense,
    matches: <String>['ترفيه', 'سينما'],
  ),
  AppCategory(
    id: 'travel',
    nameAr: 'سفر',
    nameEn: 'Travel',
    icon: AppIcons.airplane,
    color: Color(0xFF0284C7),
    kind: CategoryKind.expense,
  ),
  AppCategory(
    id: 'personal_care',
    nameAr: 'عناية شخصية',
    nameEn: 'Personal care',
    icon: AppIcons.flowerLotus,
    color: Color(0xFFDB2777),
    kind: CategoryKind.expense,
  ),
  AppCategory(
    id: 'work',
    nameAr: 'عمل',
    nameEn: 'Work',
    icon: AppIcons.briefcase,
    color: Color(0xFF475569),
    kind: CategoryKind.expense,
  ),
  AppCategory(
    id: 'business',
    nameAr: 'أعمال',
    nameEn: 'Business',
    icon: AppIcons.briefcaseMetal,
    color: Color(0xFF334155),
    kind: CategoryKind.expense,
  ),
  AppCategory(
    id: 'home_help',
    nameAr: 'مساعدة منزلية',
    nameEn: 'Domestic help',
    icon: AppIcons.broom,
    color: Color(0xFF78716C),
    kind: CategoryKind.expense,
  ),
  AppCategory(
    id: 'pets',
    nameAr: 'حيوانات أليفة',
    nameEn: 'Pets',
    icon: AppIcons.pawPrint,
    color: Color(0xFFA3E635),
    kind: CategoryKind.expense,
  ),
  AppCategory(
    id: 'gifts',
    nameAr: 'هدايا',
    nameEn: 'Gifts',
    icon: AppIcons.gift,
    color: Color(0xFFF43F5E),
    kind: CategoryKind.expense,
  ),
  AppCategory(
    id: 'insurance',
    nameAr: 'تأمين',
    nameEn: 'Insurance',
    icon: AppIcons.shieldCheck,
    color: Color(0xFF0F766E),
    kind: CategoryKind.expense,
  ),
  AppCategory(
    id: 'taxes_fees',
    nameAr: 'ضرائب ورسوم',
    nameEn: 'Taxes & fees',
    icon: AppIcons.bank,
    color: Color(0xFF78350F),
    kind: CategoryKind.expense,
  ),
  AppCategory(
    id: 'loans',
    nameAr: 'قروض',
    nameEn: 'Loans',
    icon: AppIcons.fileText,
    color: Color(0xFF7F1D1D),
    kind: CategoryKind.expense,
  ),
  AppCategory(
    id: 'savings',
    nameAr: 'مدخرات',
    nameEn: 'Savings',
    icon: AppIcons.piggyBank,
    color: Color(0xFF15803D),
    kind: CategoryKind.expense,
  ),
  AppCategory(
    id: 'investment',
    nameAr: 'استثمار',
    nameEn: 'Investments',
    icon: AppIcons.trendUp,
    color: Color(0xFF166534),
    kind: CategoryKind.expense,
  ),
  AppCategory(
    id: 'transfers',
    nameAr: 'تحويل',
    nameEn: 'Transfer',
    icon: AppIcons.arrowsLeftRight,
    color: Color(0xFF14B8A6),
    kind: CategoryKind.expense,
    matches: <String>['تحويل', 'انستاباي', 'instapay'],
  ),
  AppCategory(
    id: 'mobile_wallet',
    nameAr: 'محفظة موبايل',
    nameEn: 'Mobile wallet',
    icon: AppIcons.wallet,
    color: Color(0xFF0D9488),
    kind: CategoryKind.expense,
  ),
  AppCategory(
    id: 'atm_withdrawal',
    nameAr: 'سحب ATM',
    nameEn: 'ATM withdrawal',
    icon: AppIcons.coins,
    color: Color(0xFF6B7280),
    kind: CategoryKind.expense,
  ),
  AppCategory(
    id: 'card_payment',
    nameAr: 'سداد بطاقة',
    nameEn: 'Card settlement',
    icon: AppIcons.creditCard,
    color: Color(0xFF1E40AF),
    kind: CategoryKind.expense,
  ),
  AppCategory(
    id: 'charity',
    nameAr: 'صدقة',
    nameEn: 'Charity',
    icon: AppIcons.handHeart,
    color: Color(0xFF059669),
    kind: CategoryKind.expense,
  ),
  AppCategory(
    id: 'zakat',
    nameAr: 'زكاة',
    nameEn: 'Zakat',
    icon: AppIcons.handsPraying,
    color: Color(0xFF0B7C56),
    kind: CategoryKind.expense,
  ),
  AppCategory(
    id: 'gam3eya',
    nameAr: 'جمعية',
    nameEn: 'Gam3iya',
    icon: AppIcons.usersThree,
    color: Color(0xFF0E7490),
    kind: CategoryKind.expense,
  ),
  AppCategory(
    id: 'family',
    nameAr: 'أسرة',
    nameEn: 'Family',
    icon: AppIcons.usersFour,
    color: Color(0xFFBE185D),
    kind: CategoryKind.expense,
  ),
  AppCategory(
    id: 'bank_fees',
    nameAr: 'رسوم بنكية',
    nameEn: 'Bank fees',
    icon: AppIcons.receipt,
    color: Color(0xFFB45309),
    kind: CategoryKind.expense,
    // الرسوم والعمولات كانت بتقع في «أخرى» وتختلط بكل حاجة مش معروفة.
    matches: <String>['رسوم بنكية', 'رسوم', 'عمولة'],
  ),
  AppCategory(
    id: 'other',
    nameAr: 'أخرى',
    nameEn: 'Other',
    icon: AppIcons.squaresFour,
    color: Color(0xFF94A3B8),
    kind: CategoryKind.expense,
    matches: <String>['أخرى', 'مصاريف عامة'],
  ),
  AppCategory(
    id: 'salary',
    nameAr: 'راتب',
    nameEn: 'Salary',
    icon: AppIcons.money,
    color: Color(0xFF22C55E),
    kind: CategoryKind.income,
  ),
  AppCategory(
    id: 'freelance',
    nameAr: 'عمل حر',
    nameEn: 'Freelance',
    icon: AppIcons.laptop,
    color: Color(0xFF84CC16),
    kind: CategoryKind.income,
  ),
  AppCategory(
    id: 'bonus',
    nameAr: 'مكافأة',
    nameEn: 'Bonus',
    icon: AppIcons.gift,
    color: Color(0xFF65A30D),
    kind: CategoryKind.income,
  ),
  AppCategory(
    id: 'cashback',
    nameAr: 'كاش باك',
    nameEn: 'Cashback',
    icon: AppIcons.arrowUUpLeft,
    color: Color(0xFF4D7C0F),
    kind: CategoryKind.income,
  ),
  AppCategory(
    id: 'refund',
    nameAr: 'استرداد',
    nameEn: 'Refund',
    icon: AppIcons.arrowUDownLeft,
    color: Color(0xFF3F6212),
    kind: CategoryKind.income,
  ),
  AppCategory(
    id: 'income',
    nameAr: 'دخل',
    nameEn: 'Income',
    icon: AppIcons.arrowDown,
    color: Color(0xFF22C55E),
    kind: CategoryKind.income,
    matches: <String>['دخل', 'إيداع', 'ايداع'],
  ),
];

const AppCategory kFallbackCategory = AppCategory(
  id: 'other',
  nameAr: 'أخرى',
  nameEn: 'Other',
  icon: AppIcons.tag,
  color: Color(0xFF94A3B8),
);

/// التصنيف اللي بيخص النص المحفوظ في المعاملة.
AppCategory categoryFor(String? stored) {
  final String text = (stored ?? '').trim();
  if (text.isEmpty) return _otherCategory;
  // التصنيفات اللي المستخدم ضافها بتيجي الأول: لو هو سمّى حاجة، اختياره بيفوز.
  for (final AppCategory c in kCustomCategories) {
    if (text == c.id || text == c.nameAr) return c;
    for (final String word in c.matches) {
      if (text.contains(word)) return c;
    }
  }
  for (final AppCategory c in kCategories) {
    // المعرّف الثابت قبل الاسم: منتقي التصنيف بيحفظ `c.id` (وده اللي عمود
    // category بيوصفه)، وكان بيرجع «أخرى» لأن الدالة كانت بتطابق الاسم
    // العربي بس. المعرّفات لاتينية والأسماء عربية، فمفيش تعارض بين الاتنين.
    if (text == c.id) return c;
    // الاسم العربي بتاع التصنيف نفسه: المحلّل بيكتب نصوص من السجل مباشرة
    // («سحب ATM»، «راتب»)، ودي لازم ترجع لتصنيفها بالاسم من غير ما نضيف كلمة
    // مفتاحية لكل واحدة. المطابقة بالكلمة اللي بعدها زي ما هي.
    if (text == c.nameAr) return c;
    for (final String word in c.matches) {
      if (text.contains(word)) return c;
    }
  }
  return _otherCategory;
}

/// التصنيف من معرّفه، ولما المعرّف مش معروف بنرجع «أخرى» مش استثناء.
AppCategory categoryById(String? id) {
  for (final AppCategory c in kCustomCategories) {
    if (c.id == id) return c;
  }
  for (final AppCategory c in kCategories) {
    if (c.id == id) return c;
  }
  return _otherCategory;
}

/// صف «أخرى» نفسه من السجل، مش نسخة برّه القائمة.
AppCategory get _otherCategory => kCategories.firstWhere(
  (AppCategory c) => c.id == 'other',
  orElse: () => kFallbackCategory,
);

/// كل التصنيفات اللي المنتقي بيعرضها: الافتراضية وبعدها اللي المستخدم ضافها.
List<AppCategory> get kAllCategories => <AppCategory>[
  ...kCategories,
  ...kCustomCategories,
];
