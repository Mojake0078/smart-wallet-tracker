// بند ٥٩ — أنواع الحسابات.
//
// اللي بيتأكد: الأنواع الخمسة بتتحفظ في القاعدة زي ما هي وبتتقري زي ما هي،
// والحد الائتماني بيتخزن على كارت الائتمان بس، والنوع اللي مالوش حد بيتقال
// عليه إنه محتاج حد (بدل ما يتحسب متاح غلط)، والعنوان في كل الأنواع «الرصيد»
// بس سطر التوضيح بيختلف.
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/account_types.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../db_isolation.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  final app.DatabaseService db = app.DatabaseService.instance;

  test('الأنواع الخمسة بتتحفظ وتتقري، والحد الائتماني على الكارت بس', () async {
    await db.clearAllForTesting();
    expect(kAccountTypes.length, 5);

    int tail = 1000;
    for (final AccountTypeOption option in kAccountTypes) {
      await db.addAccount(
        bankName: 'بنك',
        accountType: option.value,
        last4: '${tail++}',
        initialBalance: 1000,
        creditLimit: option.value == 'credit_card' ? 5000 : null,
      );
    }

    final List<Map<String, dynamic>> accounts = await db.getAccounts();
    expect(accounts.length, 5);
    expect(
      accounts.map((Map<String, dynamic> a) => a['account_type']).toSet(),
      kAccountTypes.map((AccountTypeOption o) => o.value).toSet(),
      reason: 'كل نوع اتحفظ بقيمته، مفيش نوعين اتلخبطوا',
    );

    final Map<String, dynamic> card = accounts.firstWhere(
      (Map<String, dynamic> a) => a['account_type'] == 'credit_card',
    );
    expect(card['credit_limit'], closeTo(5000, 0.001));
    expect(isCreditCard('${card['account_type']}'), isTrue);
    expect(
      needsCreditLimit(card),
      isFalse,
      reason: 'الكارت له حد مسجّل، فمش محتاج حد',
    );

    final Map<String, dynamic> current = accounts.firstWhere(
      (Map<String, dynamic> a) => a['account_type'] == 'bank_current',
    );
    expect(isCreditCard('${current['account_type']}'), isFalse);
    expect(
      needsCreditLimit(current),
      isFalse,
      reason: 'الحساب الجاري مش كارت، فمش محتاج حد',
    );

    // كارت من غير حد: الشاشة بتطلب الحد بدل ما تحسب متاح غلط.
    expect(
      needsCreditLimit(<String, dynamic>{
        'account_type': 'credit_card',
        'credit_limit': null,
      }),
      isTrue,
    );

    // الأسماء في الصفوف، والنوع القديم لسه بيتقري.
    expect(accountTypeLabel('credit_card'), 'بطاقة ائتمان');
    expect(accountTypeLabel('wallet'), 'محفظة إلكترونية');
    expect(accountTypeLabel(kLegacyBankAccountType), 'حساب بنكي');

    // العنوان واحد في كل الأنواع؛ التوضيح هو اللي بيختلف.
    for (final AccountTypeOption option in kAccountTypes) {
      expect(accountBalanceLabel(option.value), 'الرصيد');
    }
    expect(accountBalanceHelper('credit_card'), contains('مديونية'));
    expect(accountBalanceHelper('wallet'), contains('المحفظة'));
    expect(accountBalanceHelper('bank_savings'), contains('الحساب'));
  });
}
