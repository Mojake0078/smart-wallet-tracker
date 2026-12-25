// البند ٤٧: إجمالي الرصيد بعد ألف رسالة — رقم نهائي محدد، مش «أكبر من صفر».
//
// الرقم المتوقع تحت محسوب من الفيكستشر نفسه (lib/sms_benchmark_fixtures.dart)
// بسكربت مستقل عن التطبيق، عشان الاختبار ما يثبتش نفسه:
//   • الألف رسالة فيها ٦٦ رسالة OTP (index % 15 == 0) و٥٠ رسالة مرفوضة
//     (index % 20 == 0)، بينهم ١٦ رقم بيحقق الشرطين → ١٠٠ رسالة مستبعدة،
//     والباقي ٩٠٠ رسالة بتتحفظ.
//   • الدخل: index % 5 == 0 بعد الاستبعاد = ١٠٠ رسالة، مبلغها
//     1000 + (index % 40) * 100 → مجموعها ٢٩٩٬٥٠٠٫٠٠.
//   • المصروف: ٨٠٠ رسالة، مبلغها 120 + (index % 25) * 35.5 → مجموعها
//     ٤٥١٬٠٠٠٫٠٠.
//   • الصافي = ٢٩٩٬٥٠٠ − ٤٥١٬٠٠٠ = −١٥١٬٥٠٠٫٠٠.
//
// الحسابات هنا كلها بنك/محفظة بفتح صفر، مش كروت ائتمان: رصيد الكارت في
// التطبيق مديونية (الشراء بيزوّدها)، فلو دخلت في الجمع يبقى مش جمع دفتر
// واحد. سلوك الكارت الائتماني متغطي في financial_integrity_test لوحده.
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart';
import 'package:smart_bank_tracker_egypt/sms_benchmark_fixtures.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_isolation.dart';

/// الصافي المتوقع بعد الألف رسالة، بالجنيه (محسوب من الفيكستشر، مش من التطبيق).
const double kExpectedClosingTotal = -151500.0;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  setUpAll(isolateTestDatabases);

  test('إجمالي الرصيد بعد ألف رسالة يساوي الصافي المحسوب من الفيكستشر',
      () async {
    final db = DatabaseService.instance;
    await db.clearAllForTesting();

    // حساب واحد لكل مرسل، بنفس اللاحقة اللي الفيكستشر بيستخدمها، وفتح صفر.
    for (final MapEntry<String, String> entry
        in benchmarkAccountSuffixes.entries) {
      await db.addAccount(
        bankName: entry.key,
        accountType: entry.key == 'VF-Cash' ? 'wallet' : 'bank_account',
        last4: entry.value,
        initialBalance: 0,
      );
    }

    final report = await db.runMandatory1000SmsBenchmark();
    final accounts = await db.getAccounts();
    final double total = accounts.fold<double>(
        0, (double sum, Map<String, dynamic> a) => sum + (a['balance'] as num).toDouble());

    expect(report['total_tested'], 1000);
    expect(report['filtered_out'], 100);
    expect(report['saved_new'], 900);
    expect(accounts, hasLength(benchmarkAccountSuffixes.length));
    expect(total, closeTo(kExpectedClosingTotal, 0.005),
        reason: 'الإجمالي بعد الألف رسالة لازم يطابق الصافي المحسوب من الفيكستشر');
  });

  test('كل حساب لوحده بيطابق الحركات اللي مرسلها بيفضل هو', () async {
    // نفس التشغيل، بس بنتأكد إن الرقم مش جاي من حساب واحد شايل كل حاجة:
    // الحركات بتتوزع على المرسلين الستة اللي الفيكستشر بيستخدمهم.
    final db = DatabaseService.instance;
    await db.clearAllForTesting();
    for (final MapEntry<String, String> entry
        in benchmarkAccountSuffixes.entries) {
      await db.addAccount(
        bankName: entry.key,
        accountType: entry.key == 'VF-Cash' ? 'wallet' : 'bank_account',
        last4: entry.value,
        initialBalance: 0,
      );
    }
    await db.runMandatory1000SmsBenchmark();
    final accounts = await db.getAccounts();
    final int moved = accounts
        .where((Map<String, dynamic> a) => (a['balance'] as num).toDouble() != 0)
        .length;
    expect(moved, benchmarkAccountSuffixes.length,
        reason: 'كل مرسل في الفيكستشر لازم يكون عنده حركة على حسابه');
  });
}
