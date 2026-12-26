/// كل النصوص اللي المستخدم بيشوفها في مسار البيانات: تسميات الحساب والنوع
/// والتاريخ والمبلغ.
///
/// السبب إن الملف ده موجود: نفس الحساب بيتكتب في التقرير وفي الإكسل وفي
/// التصدير، ولو كل ملف كتبه بنفسه كان ممكن يطلع بصيغتين. والمبلغ بيعدي على
/// `formatMoney` المشترك — القاعدة في `CONTRIBUTING-TRACKS.md` — فمفيش
/// رقم بيتنسّق هنا بإيد.
library;

import '../../account_types.dart' show kAccountTypes;
import '../../bank_directory.dart' show bankDisplayName;
import '../../money_format.dart' show formatMoney;
import 'period.dart' show oraDateAr;

/// المبلغ: نفس تنسيق التطبيق، والعملة جنب الرقم.
String oraMoney(
  double value, {
  bool withCurrency = true,
  bool signed = false,
}) => formatMoney(value, withCurrency: withCurrency, showPlus: signed);

/// عدد بالعربي: 1 «دولة»، 2 «دولتين»، 3..10 «دول»، وأكتر «دولة».
String oraCountLabel(int count, String one, String two, String few) {
  if (count == 1) return one;
  if (count == 2) return two;
  if (count >= 3 && count <= 10) return '${oraCount(count)} $few';
  return '${oraCount(count)} $one';
}

/// عدد الأيام بصيغة عربية صحيحة: 1 يوم، 2 يومين، 3..10 أيام، 11+ يوم.
///
/// «فات 8 يوم» غلط في العربي، والشاشة بتكتب الرقم ده كل مرة تفتح.
String oraDaysLabel(int days) {
  final int n = days.abs();
  if (n == 1) return 'يوم';
  if (n == 2) return 'يومين';
  if (n >= 3 && n <= 10) return '${oraCount(n)} أيام';
  return '${oraCount(n)} يوم';
}

/// رقم صحيح بفواصل الآلاف زي المبالغ، من غير خانات عشرية.
String oraCount(int value) =>
    formatMoney(value, withCurrency: false, decimals: false);

/// «3 ديسمبر 2026، 9:05 م» — الوقت بتوقيت الجهاز.
String oraDateTimeAr(DateTime when) {
  final int hour24 = when.hour;
  final int hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
  final String minute = when.minute.toString().padLeft(2, '0');
  final String suffix = hour24 < 12 ? 'ص' : 'م';
  return '${oraDateAr(when)}، $hour12:$minute $suffix';
}

/// «2026-12-03 21:05» — الشكل اللي بيتكتب في الملفات المصدّرة.
///
/// لاتيني وأرقام 123 عن قصد: الملف بيتفتح في إكسل وجوجل شيت، والصيغة دي
/// بتتقرا في أي مكان، وبتترتب كنص بنفس ترتيب الزمن.
String oraStampForFile(DateTime when) {
  String two(int v) => v.toString().padLeft(2, '0');
  return '${when.year}-${two(when.month)}-${two(when.day)} '
      '${two(when.hour)}:${two(when.minute)}';
}

/// «2026-12-03» — التاريخ في اسم الملف.
String oraDateForFileName(DateTime when) {
  String two(int v) => v.toString().padLeft(2, '0');
  return '${when.year}-${two(when.month)}-${two(when.day)}';
}

/// اسم الحساب زي ما المستخدم شايفه: البنك بالعربي وبعده آخر أربعة أرقام.
String oraAccountLabel(Map<String, dynamic> account) {
  final String bank = bankDisplayName('${account['bank_name'] ?? ''}').trim();
  final String tail = '${account['last4'] ?? ''}'.trim();
  final String name = bank.isEmpty ? 'حساب' : bank;
  return tail.isEmpty ? name : '$name • $tail';
}

/// نوع الحساب بالعربي («حساب جاري»، «بطاقة ائتمان»، …).
String oraAccountTypeLabel(String accountType) {
  for (final option in kAccountTypes) {
    if (option.value == accountType) return option.label;
  }
  return 'حساب';
}

/// نوع الحركة زي ما الرسالة بتقول عليه: خصم، إيداع، أو تحويل.
String oraMovementTypeLabel(String type) {
  switch (type) {
    case 'credit':
      return 'إيداع';
    case 'transfer':
      return 'تحويل';
    default:
      return 'خصم';
  }
}

/// وقت الحركة اللي التطبيق بيحسب بيه: وقت الرسالة، وإلا وقت التسجيل.
///
/// نفس ترتيب `spending.dart`، فالعدّ والتجميع ما يختلفوش على صف واحد.
DateTime? oraWhenOf(Map<String, dynamic> transaction) {
  final Object? raw = transaction['received_at'] ?? transaction['created_at'];
  if (raw == null) return null;
  return DateTime.tryParse(raw.toString());
}

/// الحركة دي من المحاكاة؟ العلامة نفسها اللي `DatabaseService` بيكتبها في
/// `dedupe_key`، مش عمود جديد.
bool oraIsSimulated(Map<String, dynamic> transaction) =>
    '${transaction['dedupe_key'] ?? ''}'.startsWith('simulator|');
