// بند تدقيق وحدة الفلوس (١٨ ديسمبر): «رسايل اتشالت من الكلمات» كانت بتطبع
// المبلغ بـ`toStringAsFixed(2)` بدل `formatMoney`، فمفيش فواصل آلاف والوحدة
// مكتوبة بإيدها بدل الشكل الموحّد. الاختبار ده بيمسك الرجوع للحالة القديمة.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/money_format.dart';

void main() {
  test('keywords_page بيرسم المبلغ بـformatMoney مش toStringAsFixed', () {
    final String page = File('lib/keywords_page.dart').readAsStringSync();
    expect(
      page.contains('toStringAsFixed'),
      isFalse,
      reason: 'الملف رجع ينسّق المبلغ بإيده بدل formatMoney',
    );
    expect(page.contains('formatMoney('), isTrue);
    expect(page.contains("import 'money_format.dart';"), isTrue);
  });

  test('formatMoney بيطلع فواصل آلاف والوحدة الموحّدة', () {
    expect(formatMoney(1234.5), '1,234.50 ج.م');
    expect(formatMoney(1234.5, withCurrency: false), '1,234.50');
  });
}
