/// أنواع الحساب اللي المستخدم بيختار منها في شاشة «إضافة حساب أو بطاقة بنكية»،
/// ومعاها إيه اللي بيتكتب في خانة الفلوس.
///
/// ليه ده ملف لوحده: «حساب بنكي جاري / توفير» كان اختيار واحد بمعنيين، والرقم
/// اللي بيتخزن مكانش بيفرّق بين رصيد حساب وحد متاح على كارت.
///
/// وقرار المستخدم (14 ديسمبر): «لو حساب بنكي يبقي رصيد. لو بطاقة ائتمان يبقي
/// في رصيد وسؤال عن الحد الائتماني». يعني مفيش رقم واحد بمعنيين: الرصيد رصيد
/// في كل الأنواع، والحد الائتماني خانة تانية على الكارت لوحده، والمتاح
/// (الحد ناقص الرصيد) بيتحسب على الشاشة ومابيتخزنش.
library;

import 'package:flutter/foundation.dart' show immutable;

@immutable
class AccountTypeOption {
  const AccountTypeOption(this.value, this.label);

  /// المخزّن في `accounts.account_type`.
  final String value;

  /// النص في الشيب.
  final String label;
}

/// الخمسة اختيارات، بالترتيب اللي بتظهر بيه.
const List<AccountTypeOption> kAccountTypes = <AccountTypeOption>[
  AccountTypeOption('bank_current', 'حساب جاري'),
  AccountTypeOption('bank_savings', 'حساب توفير'),
  AccountTypeOption('credit_card', 'بطاقة ائتمان'),
  AccountTypeOption('debit_card', 'بطاقة خصم مباشر'),
  AccountTypeOption('wallet', 'محفظة إلكترونية'),
];

/// النوع القديم اللي كان بيجمع «جاري / توفير» في اختيار واحد. الصفوف اللي
/// اتخزنت قبل التقسيم لسه بتتقرأ بيه، والشاشة مابقتش بتكتبه.
const String kLegacyBankAccountType = 'bank_account';

AccountTypeOption? _optionFor(String accountType) {
  for (final AccountTypeOption option in kAccountTypes) {
    if (option.value == accountType) return option;
  }
  return null;
}

/// كارت الائتمان لوحده اللي ليه خانة حد ائتماني تانية.
bool isCreditCard(String accountType) => accountType == 'credit_card';

/// كارت ائتمان من غير حد مسجّل. الحد الفاضي هو العلامة نفسها: من غيره التطبيق
/// مايقدرش يحسب المتاح، ولا يحوّل «المتاح» اللي في رسالة لمديونية — فبيسيب
/// الرصيد زي ما هو ويطلب الحد مرة واحدة بدل ما يكتب رقم غلط.
bool needsCreditLimit(Map<String, dynamic> account) =>
    isCreditCard('${account['account_type'] ?? ''}') &&
    account['credit_limit'] == null;

/// عنوان خانة الرصيد: «الرصيد» في كل الأنواع، بما فيهم الكارت — رصيد الكارت
/// هو اللي عليه، مش المتاح.
String accountBalanceLabel(String accountType) => 'الرصيد';

/// سطر التوضيح تحت خانة الرصيد، بحسب النوع.
String accountBalanceHelper(String accountType) {
  switch (accountType) {
    case 'credit_card':
      return 'اللي على الكارت دلوقتي — المديونية';
    case 'wallet':
      return 'الفلوس اللي في المحفظة دلوقتي';
    default:
      return 'الفلوس اللي في الحساب دلوقتي';
  }
}

/// اسم النوع للعرض في الصفوف. النوع القديم بيظهر «حساب بنكي» لحد ما يتحوّل.
String accountTypeLabel(String accountType) =>
    _optionFor(accountType)?.label ?? 'حساب بنكي';
