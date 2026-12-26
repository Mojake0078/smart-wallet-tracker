// Second reading layer for bank SMS. New file: lib/main.dart is untouched.
//
// It differs from the parser inside main.dart in four measured places:
//   1. the Arabic decimal separator (U+066B) and Arabic thousands separator
//      (U+066C) are normalised, so «٢٥٠٠٫10» is 2500.10 and not 2500.0;
//   2. an account written «XXX-4456» is read;
//   3. a service or hotline number is never taken as an account ending;
//   4. the merchant falls back to the bank name instead of the message tail.
import 'dart:convert';

import 'last4.dart';

class ParsedMessage {
  ParsedMessage({
    required this.bankCode,
    required this.type,
    required this.amount,
    required this.merchant,
    required this.category,
    this.last4Digits,
    this.newBalance,
  });

  final String bankCode;
  final String type;
  final double amount;
  final String merchant;
  final String category;
  final String? last4Digits;
  final double? newBalance;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'bank': bankCode,
    'type': type,
    'amount': amount,
    'merchant': merchant,
    'category': category,
    'last4': last4Digits,
    'balance': newBalance,
  };

  @override
  String toString() => jsonEncode(toJson());
}

class SmsReaderV2 {
  static const List<String> _arabicDigits = <String>[
    '٠',
    '١',
    '٢',
    '٣',
    '٤',
    '٥',
    '٦',
    '٧',
    '٨',
    '٩',
  ];

  /// Arabic-Indic digits, the Arabic decimal separator and the Arabic
  /// thousands separator all become their ASCII forms.
  static String normalize(String input) {
    var out = input;
    for (var i = 0; i < _arabicDigits.length; i++) {
      out = out.replaceAll(_arabicDigits[i], '$i');
    }
    out = out
        .replaceAll('\u066B', '.') // ٫
        .replaceAll('\u066C', ',') // ٬
        .replaceAll(RegExp(r'[\u200e\u200f\u061c\u202a-\u202e]'), '')
        .trim();
    return out;
  }

  static final RegExp _noise = RegExp(
    r'(رمز التحقق|كود التفعيل|الرقم السري المتغير|لا تشارك|OTP|verification code|statement is generated|تم إصدار كشف حساب)',
    caseSensitive: false,
  );

  static final RegExp _declined = RegExp(
    r'(تم رفض|مرفوضة|فشل|Declined|Rejected|Failed)',
    caseSensitive: false,
  );

  static final RegExp _creditHint = RegExp(
    r'(رد مبلغ|لقد تم رد|تم رد|استرداد|إلغاء تفويض|كاش باك|إضافة|قيد مبلغ|إيداع|استلام مبلغ|تحويل وارد|تحصيل شيك|تم استلام دفعة سداد|إلى حسابك|إلى حسابكم|استقبلت|Refund|Reversal|Cashback|credited|received|Top-up|Deposit|Clearance|payment.*received)',
    caseSensitive: false,
  );

  // Currency-anchored first: the balance line in the same message usually has
  // no currency in front of it, and the amount is the first one mentioned.
  static final List<RegExp> _amountPatterns = <RegExp>[
    RegExp(
      r'(?:EGP|USD|EUR|SAR)\s*([\d,]+(?:\.\d{1,2})?)',
      caseSensitive: false,
    ),
    RegExp(
      r'([\d,]+(?:\.\d{1,2})?)\s*(?:جم|جنيه|ج\.م|EGP)',
      caseSensitive: false,
    ),
    RegExp(
      r'(?:بمبلغ|مبلغ|بقيمة|قدره|for|of|charged for|Purchase of|Transfer of|Payment of)\s*(?:EGP|جم)?\s*([\d,]+(?:\.\d{1,2})?)',
      caseSensitive: false,
    ),
  ];

  // A hotline or service number is never an account ending.
  static final RegExp _serviceContext = RegExp(
    r'(اتصل|للمزيد|خدمة العملاء|call|hotline|dial)\s*(?:بـ|ب|on|at)?\s*$',
    caseSensitive: false,
  );

  static final List<RegExp> _accountPatterns = <RegExp>[
    RegExp(r'\*{2,4}\s*(\d{4})(?!\d)'),
    RegExp(r'(?:XXX|xxx)[-\s]?(\d{4})(?!\d)'),
    RegExp(r'ending\s*(?:with\s*)?(\d{4})(?!\d)', caseSensitive: false),
    RegExp(
      r'(?:account|A/C|card|حساب(?:ك|كم|ى)?|بطاقت(?:ك|كم)|رقم)\s*(?:رقم\s*)?(?:بـ\s*)?(\d{4})(?!\d)',
      caseSensitive: false,
    ),
  ];

  static final RegExp _balancePattern = RegExp(
    r'(?:الرصيد المتاح|رصيدك المتاح|رصيدك الحالي|رصيدك الفعلي|الحد الائتماني المتاح|الرصيد المتبقي|Available balance|Available credit limit|Available Limit|Avl Bal|Avl limit|Current balance|Remaining balance|available limit is now)[^\d]{0,12}([\d,]+(?:\.\d{1,2})?)',
    caseSensitive: false,
  );

  static final RegExp _ipa = RegExp(r'([a-zA-Z0-9._-]+@[a-zA-Z0-9]+)');
  static final RegExp _phone = RegExp(r'(01[0125]\d{8})');

  static final RegExp _merchantPattern = RegExp(
    r'(?:لدى|عند|من التاجر|سداد فاتورة|شراء من|\bin\b|\bat\b)\s+([A-Za-z0-9\u0600-\u06FF][A-Za-z0-9\u0600-\u06FF ._-]{1,40}?)(?=\s+(?:بتاريخ|عبر|بمبلغ|برقم|رقم|في|يوم|الساعة|on|via|for|with)\b|[.,]|$)',
    caseSensitive: false,
  );

  static ParsedMessage? parse(String sender, String rawSms) {
    final sms = normalize(rawSms);
    if (sms.isEmpty) return null;
    if (_noise.hasMatch(sms)) return null;
    if (_declined.hasMatch(sms)) return null;

    final type = _creditHint.hasMatch(sms) ? 'credit' : 'debit';

    double? amount;
    for (final pattern in _amountPatterns) {
      final match = pattern.firstMatch(sms);
      if (match == null) continue;
      final value = double.tryParse(match.group(1)!.replaceAll(',', ''));
      if (value != null && value > 0) {
        amount = value;
        break;
      }
    }
    if (amount == null) return null;

    // رسالة فيها قناع بيتحكم فيها القناع لوحده: الأرقام اللي بعد آخر قناع،
    // وأربعة بالظبط، وإلا null — مش أول أربعة أرقام في الرسالة.
    String? last4;
    if (hasMaskedTail(sms)) {
      last4 = maskedTailLast4(sms);
    } else {
      for (final pattern in _accountPatterns) {
        for (final match in pattern.allMatches(sms)) {
          final start = match.start;
          final before = sms.substring(start > 24 ? start - 24 : 0, start);
          if (_serviceContext.hasMatch(before)) continue;
          last4 = match.group(1);
          break;
        }
        if (last4 != null) break;
      }
    }

    final balMatch = _balancePattern.firstMatch(sms);
    final newBalance = balMatch == null
        ? null
        : double.tryParse(balMatch.group(1)!.replaceAll(',', ''));

    String merchant = sender.trim().isEmpty ? 'معاملة بنكية' : sender.trim();
    final ipa = _ipa.firstMatch(sms);
    final phone = _phone.firstMatch(sms);
    final merchantMatch = _merchantPattern.firstMatch(sms);
    if (ipa != null) {
      merchant = ipa.group(1)!;
    } else if (phone != null) {
      merchant = phone.group(1)!;
    } else if (merchantMatch != null &&
        merchantMatch.group(1)!.trim().length > 1) {
      merchant = merchantMatch
          .group(1)!
          .trim()
          .replaceAll(RegExp(r'[.,،؛]+$'), '');
    }

    return ParsedMessage(
      bankCode: sender.trim().isEmpty ? 'BANK' : sender.trim().toUpperCase(),
      type: type,
      amount: amount,
      merchant: merchant,
      category: classify(merchant, sms, type),
      last4Digits: last4,
      newBalance: newBalance,
    );
  }

  static String classify(String merchant, String sms, String type) {
    final text = '${merchant.toLowerCase()} ${sms.toLowerCase()}';
    // Same order as the shipped parser: a salary credit that also mentions a
    // transfer is income, and an incoming InstaPay transfer is a transfer even
    // though it is a credit. Testing credit first sent every incoming transfer
    // into the income bucket and cost 100 of the 1100 benchmark messages.
    if (type == 'credit' &&
        RegExp(r'(راتب|مرتب|salary|payroll|bonus|مكافأة)').hasMatch(text)) {
      return 'دخل واسترداد';
    }
    if (RegExp(r'(instapay|إنستاباي|تحويل|ipn|01[0125]\d{8}|@instapay)')
        .hasMatch(text))
      return 'تحويلات';
    if (type == 'credit') return 'دخل واسترداد';
    if (RegExp(
      r'(talabat|elmenus|breadfast|carrefour|spinneys|bim|kazyon|seoufi|مطعم|سوبر ماركت)',
    ).hasMatch(text)) {
      return 'طعام وبقالة';
    }
    if (RegExp(
      r'(vodafone|orange|etisalat|we|fawry|electricity|كهرباء|مياه|غاز|فاتورة|شحن)',
    ).hasMatch(text)) {
      return 'فواتير واتصالات';
    }
    if (RegExp(r'(uber|careem|indrive|total|mobil|chillout|بنزين)')
        .hasMatch(text))
      return 'مواصلات ووقود';
    if (RegExp(r'(amazon|noon|jumia|zara|b\.tech|ikea|netflix|spotify)')
        .hasMatch(text))
      return 'تسوق واشتراكات';
    return 'مصاريف عامة';
  }
}
