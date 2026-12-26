// الكاش اللي في الحسابات: قاعدة واحدة، ومكان واحد.
//
// كانت مكتوبة جوّه حساب إجمالي الرئيسية في `main.dart`. لما بقى في التطبيق
// تاني رقم بيبدأ من نفس الحاجة («تقدر تصرف النهاردة»، ومسار الرصيد، وتوقع
// الرصيد)، اتكتبت هنا عشان محدش يعمل نسخة تانية ويختلف الرقمين على الشاشة.

import 'piastres.dart';

/// الكاش اللي في الحسابات: أرصدة الحسابات المفتوحة، من غير بطاقات الائتمان.
///
/// الحد الائتماني المتاح مش فلوس في إيدك — هو حد تقدر تستلفه. والحساب المقفول
/// رصيده اتنقل للحساب الجديد، فلو اتحسب تاني الرصيد بيتضاعف.
double cashInAccounts(Iterable<Map<String, dynamic>> accounts) =>
    poundsFromPiastres(cashInAccountsPiastres(accounts));

int cashInAccountsPiastres(Iterable<Map<String, dynamic>> accounts) => accounts
    .where((Map<String, dynamic> account) => account['closed_at'] == null)
    .where(
      (Map<String, dynamic> account) =>
          account['account_type'] != 'credit_card',
    )
    .fold<int>(
      0,
      (int sum, Map<String, dynamic> account) =>
          sum + rowPoundsToPiastres(account['balance']),
    );

/// عدد الحسابات اللي ليها كاش. صفر معناه إن مفيش رصيد نبدأ منه حساب.
int cashAccountCount(Iterable<Map<String, dynamic>> accounts) => accounts
    .where((Map<String, dynamic> account) => account['closed_at'] == null)
    .where(
      (Map<String, dynamic> account) =>
          account['account_type'] != 'credit_card',
    )
    .length;
