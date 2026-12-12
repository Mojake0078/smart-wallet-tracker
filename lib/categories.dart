// التصنيفات في مكان واحد: الاسم بالعربي والإنجليزي، والأيقونة، واللون،
// والكلمات اللي بتوصّل نص التصنيف المحفوظ للتصنيف ده.
//
// إضافة تصنيف جديد = سطر واحد هنا. مفيش أي شاشة بتعرف أسماء تصنيفات من
// نفسها: القائمة وورقة التفاصيل والتحليلات كلهم بيقروا من `kCategories`.
//
// المعرّفات دي مطابقة بالحرف للي ترحيل v3 في مسار المالية بيزرعه:
// food, transport, bills, internet_mobile, shopping, health, education,
// entertainment, transfers, income, other. أي تغيير هنا لازم يتغيّر هناك.
//
// التصنيفات المحفوظة في قاعدة البيانات نص عربي حر (زي «طعام وبقالة»)، فكل
// تصنيف هنا بيعرّف `matches`: أي نص محفوظ فيه واحدة من الكلمات دي بيتبع
// التصنيف ده. الترتيب مهم — أول تطابق بيفوز، فـ«فواتير واتصالات» بتروح
// للفواتير قبل الإنترنت.
import 'package:flutter/material.dart';

@immutable
class AppCategory {
  const AppCategory({
    required this.id,
    required this.nameAr,
    required this.nameEn,
    required this.icon,
    required this.color,
    this.matches = const <String>[],
  });

  /// معرّف ثابت، بيتخزن في قاعدة البيانات.
  final String id;
  final String nameAr;
  final String nameEn;
  final IconData icon;
  final Color color;

  /// كلمات بتطابق النص المحفوظ في عمود category.
  final List<String> matches;

  /// الاسم اللي بيتعرض في الواجهة العربية.
  String get label => nameAr;
}

/// التصنيفات الافتراضية. صاحب المشروع سمّى أكل ومواصلات وإنترنت كمثال، والباقي
/// مقترح لحد ما يقول ناقص إيه.
const List<AppCategory> kCategories = <AppCategory>[
  AppCategory(
    id: 'food',
    nameAr: 'أكل ومطاعم',
    nameEn: 'Food & dining',
    icon: Icons.restaurant,
    color: Color(0xFF10B981),
    matches: <String>['طعام', 'مطعم', 'بقالة', 'سوبر ماركت'],
  ),
  AppCategory(
    id: 'transport',
    nameAr: 'مواصلات',
    nameEn: 'Transport',
    icon: Icons.directions_car,
    color: Color(0xFF3B82F6),
    matches: <String>['مواصلات', 'وقود', 'بنزين', 'تاكسي'],
  ),
  AppCategory(
    id: 'bills',
    nameAr: 'فواتير ومرافق',
    nameEn: 'Bills & utilities',
    icon: Icons.receipt_long,
    color: Color(0xFFF59E0B),
    matches: <String>['فواتير', 'مرافق', 'كهرباء', 'مياه', 'غاز'],
  ),
  AppCategory(
    id: 'internet_mobile',
    nameAr: 'إنترنت وموبايل',
    nameEn: 'Internet & mobile',
    icon: Icons.wifi,
    color: Color(0xFF06B6D4),
    matches: <String>['إنترنت', 'انترنت', 'اتصالات', 'موبايل', 'شحن رصيد'],
  ),
  AppCategory(
    id: 'shopping',
    nameAr: 'تسوق',
    nameEn: 'Shopping',
    icon: Icons.shopping_bag,
    color: Color(0xFF8B5CF6),
    matches: <String>['تسوق', 'اشتراكات'],
  ),
  AppCategory(
    id: 'health',
    nameAr: 'صحة',
    nameEn: 'Health',
    icon: Icons.local_hospital,
    color: Color(0xFFEF4444),
    matches: <String>['صحة', 'دواء', 'صيدلية', 'عيادة', 'مستشفى'],
  ),
  AppCategory(
    id: 'education',
    nameAr: 'تعليم',
    nameEn: 'Education',
    icon: Icons.school,
    color: Color(0xFF6366F1),
    matches: <String>['تعليم', 'مدرسة', 'جامعة', 'كورس'],
  ),
  AppCategory(
    id: 'entertainment',
    nameAr: 'ترفيه',
    nameEn: 'Entertainment',
    icon: Icons.movie,
    color: Color(0xFFEC4899),
    matches: <String>['ترفيه', 'سينما', 'ألعاب'],
  ),
  AppCategory(
    id: 'transfers',
    nameAr: 'تحويلات',
    nameEn: 'Transfers',
    icon: Icons.swap_horiz,
    color: Color(0xFF14B8A6),
    matches: <String>['تحويل'],
  ),
  AppCategory(
    id: 'income',
    nameAr: 'دخل واسترداد',
    nameEn: 'Income & refunds',
    icon: Icons.arrow_downward,
    color: Color(0xFF22C55E),
    matches: <String>['دخل', 'راتب', 'مرتب', 'استرداد', 'كاش باك'],
  ),
  AppCategory(
    id: 'other',
    nameAr: 'أخرى',
    nameEn: 'Other',
    icon: Icons.category_outlined,
    color: Color(0xFF94A3B8),
    matches: <String>['مصاريف عامة', 'أخرى', 'اخرى'],
  ),
];

/// تصنيف «أخرى»، بيرجع لما مفيش تطابق.
const AppCategory kFallbackCategory = AppCategory(
  id: 'other',
  nameAr: 'أخرى',
  nameEn: 'Other',
  icon: Icons.category_outlined,
  color: Color(0xFF94A3B8),
);

/// التصنيف اللي بيخص النص المحفوظ في المعاملة.
AppCategory categoryFor(String? stored) {
  final String text = (stored ?? '').trim();
  if (text.isEmpty) return kFallbackCategory;
  for (final AppCategory c in kCategories) {
    for (final String word in c.matches) {
      if (text.contains(word)) return c;
    }
  }
  return kFallbackCategory;
}

/// التصنيف من معرّفه، ولما المعرّف مش معروف بنرجع «أخرى» مش استثناء.
AppCategory categoryById(String? id) {
  for (final AppCategory c in kCategories) {
    if (c.id == id) return c;
  }
  return kFallbackCategory;
}
