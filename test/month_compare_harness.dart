import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/month_compare.dart';
import 'shot_helper.dart';

/// نفس الخطوط اللي باقي ملفات اللقطات بتحمّلها، من مسارات موجودة على الـrunner
/// وفوق الماكينة التانية: DejaVu باسم Roboto (فيه عربي) وأيقونات Flutter من
/// FLUTTER_ROOT.
///
/// قبل كده كان بيحمّل `/downloads/IBMPlexSansArabic-*.ttf` «لو موجود»، ومفيش
/// ملف منهم على الـrunner، فكان بيرسم كل حرف مربع فاضي (tofu) ويكمّل. الصور
/// المرجعية بتتولّد من نفس الرندرة دي، فلو مشيت كده كانت هتسجّل مربعات
/// مرجعًا معتمدًا.
Future<void> loadFonts() async {
  final loader = FontLoader('Roboto');
  for (final path in const [
    '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',
    '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',
  ]) {
    final f = File(path);
    if (!f.existsSync()) {
      throw StateError('خط الاختبار مش موجود: $path — الرندرة هتطلع مربعات');
    }
    loader.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
  }
  await loader.load();
  final flutterRoot = Platform.environment['FLUTTER_ROOT'] ??
      '${Platform.environment['HOME']}/flutter';
  final icons = File(
      '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  if (!icons.existsSync()) {
    throw StateError('أيقونات Flutter مش موجودة: ${icons.path}');
  }
  final iconLoader = FontLoader('MaterialIcons');
  iconLoader.addFont(Future.value(ByteData.sublistView(icons.readAsBytesSync())));
  await iconLoader.load();
}

/// تاريخ ثابت لكل الرندرات.
final DateTime kNow = DateTime(2026, 12, 10);

/// ست شهور من المعاملات. لكل شهر راتب (دخل)، ومصروفات، واسترداد في
/// ديسمبر وأكتوبر. الصافي: ديسمبر 7896، نوفمبر 2400، أكتوبر 4000،
/// سبتمبر 4100، أغسطس 2400، يوليو 2200.
List<Map<String, dynamic>> fakeTransactions() {
  const byMonthsAgo = <int, List<double>>{
    0: [1850, 1200, 1104, 400],
    1: [3200, 2100, 1500, 800],
    2: [2400, 1400, 900, 500],
    3: [2100, 1500, 800, 500],
    4: [2600, 1900, 900, 700],
    5: [2800, 1600, 900, 500],
  };
  const salaryByMonthsAgo = <int, double>{
    0: 12000,
    1: 10000,
    2: 9000,
    3: 9000,
    4: 8500,
    5: 8000,
  };
  const refundByMonthsAgo = <int, double>{0: 450, 2: 200};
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
    out.add({
      'id': out.length + 1,
      'account_id': 1,
      'title': 'راتب',
      'type': 'credit',
      'amount': salaryByMonthsAgo[ago],
      'category': 'دخل واسترداد',
      'raw_sms':
          'تم إضافة مبلغ ${salaryByMonthsAgo[ago]} جم إلى حسابك رقم ***4512 (تحويل راتب)',
      'created_at': DateTime(month.year, month.month, 1).toIso8601String(),
    });
    final refund = refundByMonthsAgo[ago];
    if (refund != null) {
      out.add({
        'id': out.length + 1,
        'account_id': 1,
        'title': 'NOON.COM',
        'type': 'credit',
        'amount': refund,
        'category': 'دخل واسترداد',
        'raw_sms':
            'Refund Alert: EGP $refund from NOON.COM has been credited back to your card',
        'created_at': DateTime(month.year, month.month, 7).toIso8601String(),
      });
    }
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

Widget harness({required bool dark, List<Map<String, dynamic>>? transactions}) {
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
            MonthCompareCard(transactions: transactions ?? fakeTransactions(), now: kNow),
          ],
        ),
      ),
    ),
  );
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 120));
    drainPlatformExceptions(tester);
  }
}


/// نفس البيانات بس من غير أي حركة في نوفمبر، عشان يبان شكل الشهر اللي
/// مفيهوش بيانات وسطر المقارنة لما الشهر اللي فات يبقى فاضي.
List<Map<String, dynamic>> fakeTransactionsWithGap() => fakeTransactions()
    .where((t) => DateTime.parse(t['created_at'] as String).month != 11)
    .toList();
