// نص الشاشات: الأعمار والتواريخ والنِسب.
//
// كل الأرقام هنا بأرقام لاتينية (123) زي باقي التطبيق، والكلام عربي. ومفيش
// رقم بيطلع من غير ما يتقال جانبه إمتى اتحسب أو من فين جاي.
library;

import '../../instalments.dart' show kArabicMonths;

/// «3:45 م» — ساعة الدقيقة بالعربي.
String clockLabel(DateTime value) {
  final DateTime local = value.toLocal();
  final int hour24 = local.hour;
  final int hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
  final String period = hour24 < 12 ? 'ص' : 'م';
  return '$hour12:${local.minute.toString().padLeft(2, '0')} $period';
}

/// «17 ديسمبر 3:45 م».
String dateTimeLabel(DateTime value) {
  final DateTime local = value.toLocal();
  return '${local.day} ${kArabicMonths[local.month - 1]} ${clockLabel(local)}';
}

/// «17 ديسمبر».
String dateLabel(DateTime value) {
  final DateTime local = value.toLocal();
  return '${local.day} ${kArabicMonths[local.month - 1]}';
}

/// عمر رقم: «دلوقتي»، «قبل 3 دقايق»، «قبل ساعتين»، «قبل 5 أيام».
///
/// العمر هو الفرق بين الساعة اللي على الجهاز ووقت المصدر، وده اللي الشاشة
/// بتكتبه جنب كل سعر — عشان الرقم القديم ما يبقاش شكله جديد.
String ageLabel(Duration age) {
  if (age.isNegative) return 'دلوقتي';
  final int minutes = age.inMinutes;
  if (minutes < 1) return 'دلوقتي';
  if (minutes == 1) return 'قبل دقيقة';
  if (minutes == 2) return 'قبل دقيقتين';
  if (minutes < 60) return 'قبل $minutes دقايق';
  final int hours = age.inHours;
  if (hours == 1) return 'قبل ساعة';
  if (hours == 2) return 'قبل ساعتين';
  if (hours < 24) return 'قبل $hours ساعات';
  final int days = age.inDays;
  if (days == 1) return 'قبل يوم';
  if (days == 2) return 'قبل يومين';
  if (days < 30) return 'قبل $days أيام';
  final int months = days ~/ 30;
  if (months == 1) return 'قبل شهر';
  if (months == 2) return 'قبل شهرين';
  return 'قبل $months شهور';
}

/// «+3.1٪» / «-0.9٪». النسبة مش فلوس، فمش بتعدّي على منسّق الفلوس.
String percentLabel(double? value, {bool withSign = true}) {
  if (value == null) return '—';
  final String sign = value > 0 && withSign ? '+' : '';
  return '$sign${value.toStringAsFixed(1)}٪';
}

/// «12.5 جرام» — الجرام بخانة عشرية واحدة، والكسر بيتشال لو صفر.
String gramsLabel(double grams) {
  final bool whole = (grams - grams.roundToDouble()).abs() < 0.005;
  return '${whole ? grams.toStringAsFixed(0) : grams.toStringAsFixed(2)} جرام';
}

/// «عيار 21».
String karatLabel(int karat) => 'عيار $karat';

/// «12.5 سهم» — الكمية ممكن تكون كسرية في بعض الأوراق.
String sharesLabel(double qty) {
  final bool whole = (qty - qty.roundToDouble()).abs() < 0.0000001;
  return '${whole ? qty.toStringAsFixed(0) : qty.toStringAsFixed(2)} سهم';
}
