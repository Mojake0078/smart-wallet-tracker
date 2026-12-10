import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/month_compare.dart';

Future<void> loadFonts() async {
  final loader = FontLoader('Roboto');
  for (final path in const [
    '/downloads/IBMPlexSansArabic-Regular.ttf',
    '/downloads/IBMPlexSansArabic-Medium.ttf',
    '/downloads/IBMPlexSansArabic-SemiBold.ttf',
    '/downloads/IBMPlexSansArabic-Bold.ttf',
  ]) {
    final f = File(path);
    if (f.existsSync()) {
      loader.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    }
  }
  await loader.load();
  final icons = File(
      '/tmp/f324/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  if (icons.existsSync()) {
    final iconLoader = FontLoader('MaterialIcons');
    iconLoader.addFont(Future.value(ByteData.sublistView(icons.readAsBytesSync())));
    await iconLoader.load();
  }
}

/// تاريخ ثابت لكل الرندرات.
final DateTime kNow = DateTime(2026, 12, 10);

/// ست شهور من المعاملات: ديسمبر 4104، نوفمبر 7600، أكتوبر 5200،
/// سبتمبر 4900، أغسطس 6100، يوليو 5800. ومعاها راتب (credit) لازم يتجاهل.
List<Map<String, dynamic>> fakeTransactions() {
  const byMonthsAgo = <int, List<double>>{
    0: [1850, 1200, 654, 400],
    1: [3200, 2100, 1500, 800],
    2: [2400, 1400, 900, 500],
    3: [2100, 1500, 800, 500],
    4: [2600, 1900, 900, 700],
    5: [2800, 1600, 900, 500],
  };
  const titles = ['سوبر ماركت', 'تحويل إنستاباي', 'فاتورة كهرباء', 'شراء أونلاين'];
  const categories = ['طعام وبقالة', 'تحويلات إنستاباي', 'فواتير واتصالات', 'تسوق وأخرى'];
  final out = <Map<String, dynamic>>[];
  byMonthsAgo.forEach((ago, amounts) {
    final month = DateTime(kNow.year, kNow.month - ago);
    for (var i = 0; i < amounts.length; i++) {
      out.add({
        'id': out.length + 1,
        'account_id': 1,
        'title': titles[i],
        'type': 'debit',
        'amount': amounts[i],
        'category': categories[i],
        'raw_sms': 'fake-${out.length}',
        'created_at': DateTime(month.year, month.month, 5 + i).toIso8601String(),
      });
    }
  });
  out.add({
    'id': 900,
    'account_id': 1,
    'title': 'راتب',
    'type': 'credit',
    'amount': 15000.0,
    'category': 'راتب',
    'raw_sms': 'fake-salary',
    'created_at': DateTime(kNow.year, kNow.month, 1).toIso8601String(),
  });
  return out;
}

/// نفس الثيمين اللي في main.dart، عشان الرندر يبان زي التطبيق بالظبط.
ThemeData lightTheme() => ThemeData(
      brightness: Brightness.light,
      scaffoldBackgroundColor: const Color(0xFFF8FAFC),
      cardColor: Colors.white,
      primaryColor: const Color(0xFF065F46),
    );

ThemeData darkTheme() => ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: const Color(0xFF0B1315),
      cardColor: const Color(0xFF132024),
      primaryColor: const Color(0xFF10B981),
    );

Widget harness({required bool dark}) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: lightTheme(),
    darkTheme: darkTheme(),
    themeMode: dark ? ThemeMode.dark : ThemeMode.light,
    home: Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'تحليل المصاريف الشهرية',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: dark ? Colors.white : Colors.black87,
              ),
            ),
            const SizedBox(height: 12),
            MonthCompareCard(transactions: fakeTransactions(), now: kNow),
          ],
        ),
      ),
    ),
  );
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 120));
    while (tester.takeException() != null) {}
  }
}
